// Package api is the HTTP surface of Buddy's payments gateway.
//
// Messengers are no longer served here: they are a feature of the Decillion node
// (its `messenger` action namespace), which the Flutter client calls directly. What
// is left is selling credits through a Bale bot (see package balepay), which the
// node does not do. A person proves their Decillion identity once and gets a
// short-lived session for it.
//
// Everything except /session and /health needs a session.
package api

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/keyhmoham/buddy/gateway/internal/identity"
)

// Prefix is where the gateway is mounted.
const Prefix = "/_buddy/v1"

// Verifier proves a Decillion identity.
type Verifier interface {
	Verify(ctx context.Context, p identity.Proof) (string, error)
}

// Server is the HTTP API.
type Server struct {
	Sessions *identity.Sessions
	Verifier Verifier
	Log      *slog.Logger
	// Allowed restricts sign-in to these accounts when set.
	Allowed map[string]bool

	// BalePay sells credits through a Bale bot (nil: not set up on this server).
	BalePay BalePayments

	limiter    *limiter
	payLimiter *limiter
}

// New wires a server.
func New(s *Server) *Server {
	if s.Log == nil {
		s.Log = slog.Default()
	}
	s.limiter = newLimiter(30, time.Minute)
	s.payLimiter = newLimiter(10, time.Minute)
	return s
}

type ctxKey int

const accountKey ctxKey = 1

type routeDef struct {
	pattern string
	handler http.HandlerFunc
}

// routes lists every route of the API with its handler (already protected).
func (s *Server) routes() []routeDef {
	return []routeDef{
		{"GET /health", s.health},
		{"POST /session", s.session},

		{"GET /payments/bale", s.auth(s.balePayInfo)},
		{"POST /payments/bale/checkout", s.auth(s.balePayCheckout)},
		{"GET /payments/bale/{id}", s.auth(s.balePayStatus)},
	}
}

// Handler returns the API's handler.
func (s *Server) Handler() http.Handler {
	mux := http.NewServeMux()
	for _, r := range s.routes() {
		method, path, _ := strings.Cut(r.pattern, " ")
		mux.HandleFunc(method+" "+Prefix+path, r.handler)
	}
	return s.wrap(mux)
}

// wrap adds the protections every answer gets.
func (s *Server) wrap(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("Referrer-Policy", "no-referrer")
		h.Set("Cache-Control", "no-store")
		defer func() {
			if v := recover(); v != nil {
				fail(w, fmt.Errorf("panic in %s %s: %v", r.Method, r.URL.Path, v), s.Log)
			}
		}()
		next.ServeHTTP(w, r)
	})
}

// auth requires a valid session.
func (s *Server) auth(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		tok := strings.TrimSpace(strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer "))
		account, err := s.Sessions.Check(tok)
		if err != nil {
			fail(w, err, s.Log)
			return
		}
		if len(s.Allowed) > 0 && !s.Allowed[account] {
			fail(w, errForbidden, s.Log)
			return
		}
		next(w, r.WithContext(context.WithValue(r.Context(), accountKey, account)))
	}
}

func accountOf(r *http.Request) string { a, _ := r.Context().Value(accountKey).(string); return a }

// ---- JSON helpers ----------------------------------------------------------

const maxJSON = 1 << 20

func decode(w http.ResponseWriter, r *http.Request, into any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, maxJSON)
	dec := json.NewDecoder(r.Body)
	if err := dec.Decode(into); err != nil && !errors.Is(err, io.EOF) {
		failCode(w, http.StatusBadRequest, "bad_request", "the request body is not valid JSON")
		return false
	}
	return true
}

func write(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

type apiError struct {
	Code    string `json:"code"`
	Message string `json:"message"`
	Source  string `json:"source,omitempty"`
}

func failCode(w http.ResponseWriter, status int, code, msg string) {
	write(w, status, map[string]any{"error": apiError{Code: code, Message: msg}})
}

var errForbidden = errors.New("forbidden")

// newRef makes a short reference for one unexpected error.
func newRef() string {
	b := make([]byte, 4)
	if _, err := rand.Read(b); err != nil {
		return "unknown"
	}
	return hex.EncodeToString(b)
}

// fail turns any error into an answer.
func fail(w http.ResponseWriter, err error, log *slog.Logger) {
	switch {
	case errors.Is(err, identity.ErrExpired):
		failCode(w, http.StatusUnauthorized, "session_expired", "your session has expired")
	case errors.Is(err, identity.ErrBadSession):
		failCode(w, http.StatusUnauthorized, "unauthenticated", "sign in first")
	case errors.Is(err, identity.ErrInvalidProof):
		failCode(w, http.StatusUnauthorized, "invalid_proof", "your sign-in could not be checked")
	case errors.Is(err, identity.ErrNotAPerson):
		failCode(w, http.StatusForbidden, "not_a_person", err.Error())
	case errors.Is(err, identity.ErrNodeUnreachable):
		failCode(w, http.StatusBadGateway, "node_unreachable", "the Decillion node could not be reached")
	case errors.Is(err, errForbidden):
		failCode(w, http.StatusForbidden, "forbidden", "this gateway is not open to your account")
	case errors.Is(err, context.DeadlineExceeded), errors.Is(err, context.Canceled):
		failCode(w, http.StatusGatewayTimeout, "timeout", "that took too long")
	default:
		// The person gets a short reference, the log gets the same reference and the real
		// cause, so a report of "something went wrong" can be matched to what happened.
		ref := newRef()
		log.Error("unexpected error", "ref", ref, "error", err)
		failCode(w, http.StatusInternalServerError, "internal", "something went wrong on the server (reference "+ref+")")
	}
}

// ---- small helpers ---------------------------------------------------------

// remoteIP is the caller's address as nginx reports it; only a loopback peer
// (nginx) is trusted to say so.
func remoteIP(r *http.Request) string {
	host, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil {
		host = r.RemoteAddr
	}
	if ip := net.ParseIP(host); ip != nil && ip.IsLoopback() {
		if real := strings.TrimSpace(r.Header.Get("X-Real-IP")); real != "" {
			return real
		}
	}
	return host
}

type limiter struct {
	mu    sync.Mutex
	max   int
	every time.Duration
	hits  map[string][]time.Time
}

func newLimiter(max int, every time.Duration) *limiter {
	return &limiter{max: max, every: every, hits: map[string][]time.Time{}}
}

func (l *limiter) allow(key string) bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	now := time.Now()
	recent := l.hits[key][:0]
	for _, t := range l.hits[key] {
		if now.Sub(t) < l.every {
			recent = append(recent, t)
		}
	}
	if len(recent) >= l.max {
		l.hits[key] = recent
		return false
	}
	l.hits[key] = append(recent, now)
	if len(l.hits) > 4096 { // bound memory under a flood of distinct addresses
		for k, v := range l.hits {
			if len(v) == 0 || now.Sub(v[len(v)-1]) >= l.every {
				delete(l.hits, k)
			}
		}
	}
	return true
}
