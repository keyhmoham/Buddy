// Package config reads the payments gateway's settings from the environment.
//
// Nothing here is ever sent to a client.
package config

import (
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/keyhmoham/buddy/gateway/internal/balepay"
)

// Config is everything the gateway needs to run.
type Config struct {
	// Addr is where the gateway listens.
	Addr string
	// DecillionURL is the node every person signs in to.
	DecillionURL string
	// SessionSecret signs gateway sessions.
	SessionSecret []byte
	// SessionTTL is how long a gateway session lasts before the client proves
	// its Decillion identity again.
	SessionTTL time.Duration
	// DatabaseURL is the gateway's own PostgreSQL login. It keeps the payments in
	// the "gateway" schema, which it makes when missing.
	DatabaseURL string
	// DataDir holds only what the gateway keeps on disk: the session secret
	// when none was configured.
	DataDir string
	// AllowedAccounts, when set, restricts the gateway to those Decillion
	// accounts (comma-separated ids). Empty: every person the node signs in.
	AllowedAccounts map[string]bool
	// BalePay is the Bale bot payment service's settings; nil when no BUDDY_BALE_*
	// secret is set (credits cannot be bought through Bale).
	BalePay *balepay.Config
}

// Getenv is os.Getenv, replaceable in tests.
type Getenv func(string) string

// Load reads the configuration. It returns every problem at once.
func Load(get Getenv) (*Config, error) {
	if get == nil {
		get = os.Getenv
	}
	def := func(key, fallback string) string {
		if v := strings.TrimSpace(get(key)); v != "" {
			return v
		}
		return fallback
	}
	c := &Config{
		Addr:         def("BUDDY_GATEWAY_ADDR", "127.0.0.1:8480"),
		DecillionURL: strings.TrimRight(def("DECILLION_API_URL", "https://preview.decillionai.com"), "/"),
		DatabaseURL:  def("BUDDY_GATEWAY_DATABASE_URL", ""),
		DataDir:      def("BUDDY_DATA_DIR", "/data/gateway"),
		SessionTTL:   30 * time.Minute,
	}
	if v := get("BUDDY_SESSION_TTL"); strings.TrimSpace(v) != "" {
		d, err := time.ParseDuration(strings.TrimSpace(v))
		if err != nil || d < time.Minute {
			return nil, fmt.Errorf("BUDDY_SESSION_TTL must be a duration of at least 1m, got %q", v)
		}
		c.SessionTTL = d
	}
	if raw := strings.TrimSpace(get("BUDDY_ALLOWED_ACCOUNTS")); raw != "" {
		c.AllowedAccounts = map[string]bool{}
		for _, id := range strings.Split(raw, ",") {
			if id = strings.ToLower(strings.TrimSpace(id)); id != "" {
				c.AllowedAccounts[id] = true
			}
		}
	}

	var problems []error
	if c.DatabaseURL == "" {
		problems = append(problems, errors.New("BUDDY_GATEWAY_DATABASE_URL is required "))
	}
	if !strings.HasPrefix(c.DecillionURL, "http://") && !strings.HasPrefix(c.DecillionURL, "https://") {
		problems = append(problems, fmt.Errorf("DECILLION_API_URL must be an http(s) URL, got %q", c.DecillionURL))
	}
	if s := strings.TrimSpace(get("BUDDY_SESSION_SECRET")); s != "" {
		if len(s) < 32 {
			problems = append(problems, errors.New("BUDDY_SESSION_SECRET must be at least 32 characters"))
		}
		c.SessionSecret = []byte(s)
	}
	pay, payProblems := balepay.LoadConfig(balepay.Getenv(get))
	problems = append(problems, payProblems...)
	c.BalePay = pay
	if len(problems) > 0 {
		return nil, errors.Join(problems...)
	}
	return c, nil
}

// EnsureSessionSecret generates and persists a session secret when none was
// configured, so sessions survive a restart without anyone choosing a secret.
func (c *Config) EnsureSessionSecret() error {
	if len(c.SessionSecret) > 0 {
		return nil
	}
	if err := os.MkdirAll(c.DataDir, 0o700); err != nil {
		return err
	}
	path := filepath.Join(c.DataDir, "session.secret")
	if b, err := os.ReadFile(path); err == nil && len(strings.TrimSpace(string(b))) >= 32 {
		c.SessionSecret = []byte(strings.TrimSpace(string(b)))
		return nil
	}
	raw := make([]byte, 32)
	if _, err := rand.Read(raw); err != nil {
		return err
	}
	secret := hex.EncodeToString(raw)
	if err := os.WriteFile(path, []byte(secret+"\n"), 0o600); err != nil {
		return err
	}
	c.SessionSecret = []byte(secret)
	return nil
}
