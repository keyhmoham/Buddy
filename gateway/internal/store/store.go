// Package store keeps the payments gateway's durable state in PostgreSQL.
//
// The only thing it keeps is the Bale credit payments (see payments.go): money
// records that must survive a restart and are never cached.
//
// The state lives in the "gateway" schema of the database named by
// BUDDY_GATEWAY_DATABASE_URL. Every name is schema-qualified, so nothing depends
// on the connection's search_path, which a connection pooler may not carry over.
package store

import (
	"context"
	"fmt"
	"sync"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// Schema is the PostgreSQL schema the gateway owns.
const Schema = "gateway"

// Store keeps the payments in PostgreSQL (or in memory, for tests).
type Store struct {
	pool *pgxpool.Pool // nil: in memory only (tests)

	// payments is the in-memory copy used when there is no database (tests). With a
	// database, payments are always read from it: money records are never cached.
	pmu      sync.Mutex
	payments map[string]Payment
}

// NewMemory is a store that keeps nothing across restarts, for tests.
func NewMemory() *Store { return &Store{} }

// Open connects to the database at dsn and makes the schema and tables when they are
// not there.
func Open(ctx context.Context, dsn string) (*Store, error) {
	cfg, err := pgxpool.ParseConfig(dsn)
	if err != nil {
		return nil, fmt.Errorf("the gateway's database address is not valid: %w", err)
	}
	// The gateway makes few, short queries; a small pool is kind to a shared
	// database that caps connections.
	cfg.MaxConns = 4
	cfg.MinConns = 0
	cfg.MaxConnIdleTime = 5 * time.Minute
	cfg.HealthCheckPeriod = time.Minute
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, err
	}
	s := &Store{pool: pool}
	if err := s.init(ctx); err != nil {
		pool.Close()
		return nil, err
	}
	return s, nil
}

// Close releases the database connections.
func (s *Store) Close() {
	if s.pool != nil {
		s.pool.Close()
	}
}

func (s *Store) init(ctx context.Context) error {
	if _, err := s.pool.Exec(ctx, `CREATE SCHEMA IF NOT EXISTS `+Schema); err != nil {
		return fmt.Errorf("making the gateway's schema: %w", err)
	}
	for _, m := range paymentMigrations {
		if _, err := s.pool.Exec(ctx, m); err != nil {
			return fmt.Errorf("making the gateway's tables: %w", err)
		}
	}
	return nil
}

const writeTimeout = 10 * time.Second
