// Command buddy-gateway is Buddy's payments gateway: it sells Decillion credits
// through a Bale bot (docs/bale-payments.md).
//
//	buddy-gateway              run the gateway
//	buddy-gateway healthcheck  exit 0 when a running gateway answers
//
// Messengers are not served here. They are a feature of the Decillion node (its
// `messenger` action namespace) and the Buddy client calls the node for them.
//
// It is configured only through the environment (see internal/config).
package main

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/keyhmoham/buddy/gateway/internal/api"
	"github.com/keyhmoham/buddy/gateway/internal/balepay"
	"github.com/keyhmoham/buddy/gateway/internal/config"
	"github.com/keyhmoham/buddy/gateway/internal/identity"
	"github.com/keyhmoham/buddy/gateway/internal/store"
)

func main() {
	// Deployments from before the rename (Aseman → Buddy) still set ASEMAN_* variables.
	if old := config.ImportLegacyEnv(); len(old) > 0 {
		fmt.Fprintf(os.Stderr, "buddy-gateway: using the old ASEMAN_* names of %s; rename them to BUDDY_*\n", strings.Join(old, ", "))
	}
	if len(os.Args) > 1 && os.Args[1] == "healthcheck" {
		os.Exit(healthcheck())
	}
	log := slog.New(slog.NewJSONHandler(os.Stderr, nil))
	if err := run(log); err != nil {
		log.Error("the gateway stopped", "error", err)
		os.Exit(1)
	}
}

func healthcheck() int {
	addr := os.Getenv("BUDDY_GATEWAY_ADDR")
	if addr == "" {
		addr = "127.0.0.1:8480"
	}
	c := &http.Client{Timeout: 3 * time.Second}
	resp, err := c.Get("http://" + addr + api.Prefix + "/health")
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 1
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		fmt.Fprintln(os.Stderr, "unhealthy:", resp.Status)
		return 1
	}
	return 0
}

func run(log *slog.Logger) error {
	cfg, err := config.Load(nil)
	if err != nil {
		return err
	}
	if err := cfg.EnsureSessionSecret(); err != nil {
		return fmt.Errorf("session secret: %w", err)
	}
	st, err := store.Open(context.Background(), cfg.DatabaseURL)
	if err != nil {
		return fmt.Errorf("state: %w", err)
	}
	defer st.Close()

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	srv := api.New(&api.Server{
		Sessions: &identity.Sessions{Secret: cfg.SessionSecret, TTL: cfg.SessionTTL},
		Verifier: &identity.Verifier{NodeURL: cfg.DecillionURL},
		Log:      log, Allowed: cfg.AllowedAccounts,
	})

	// Selling credits through a Bale bot is off unless the operator set its secrets.
	// (Assign only a real service: a nil *Service in the interface would read as "on".)
	payDone := make(chan struct{})
	if cfg.BalePay != nil {
		pay := balepay.New(cfg.BalePay, balepay.Deps{Store: st, DecillionURL: cfg.DecillionURL, Log: log})
		srv.BalePay = pay
		go func() { defer close(payDone); pay.Run(ctx) }()
	} else {
		close(payDone)
	}

	httpSrv := &http.Server{
		Addr: cfg.Addr, Handler: srv.Handler(),
		ReadHeaderTimeout: 10 * time.Second, WriteTimeout: 30 * time.Second, IdleTimeout: 2 * time.Minute,
	}
	errc := make(chan error, 1)
	go func() { errc <- httpSrv.ListenAndServe() }()
	log.Info("the payments gateway is up", "addr", cfg.Addr, "node", cfg.DecillionURL, "bale_payments", cfg.BalePay != nil)

	select {
	case err := <-errc:
		if !errors.Is(err, http.ErrServerClosed) {
			return err
		}
	case <-ctx.Done():
		shutdown, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		err := httpSrv.Shutdown(shutdown)
		<-payDone
		return err
	}
	return nil
}
