package store

import (
	"context"
	"os"
	"testing"
)

// The persistence tests need a PostgreSQL where the gateway schema may be made:
// BUDDY_TEST_DATABASE_URL. Without one they skip.
func testDSN(t *testing.T) string {
	t.Helper()
	dsn := os.Getenv("BUDDY_TEST_DATABASE_URL")
	if dsn == "" {
		t.Skip("needs BUDDY_TEST_DATABASE_URL, a PostgreSQL where the gateway schema may be made")
	}
	return dsn
}

func open(t *testing.T, dsn string) *Store {
	t.Helper()
	s, err := Open(context.Background(), dsn)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(s.Close)
	return s
}
