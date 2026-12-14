package api

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/keyhmoham/buddy/gateway/internal/identity"
)

const (
	acctA = "0000000000000001aaaaaaaaaaaaaaaa"
	acctB = "0000000000000001bbbbbbbbbbbbbbbb"
)

// fakeVerifier is the Decillion node's check of a proof: "good-<account>" authenticates that
// account once; anything else is refused.
type fakeVerifier struct {
	mu   sync.Mutex
	used map[string]bool
	down bool
}

func (v *fakeVerifier) Verify(_ context.Context, p identity.Proof) (string, error) {
	if v.down {
		return "", identity.ErrNodeUnreachable
	}
	v.mu.Lock()
	defer v.mu.Unlock()
	if v.used == nil {
		v.used = map[string]bool{}
	}
	acct, ok := strings.CutPrefix(p.Nonce, "good-")
	if !ok || v.used[p.Nonce] {
		return "", identity.ErrInvalidProof
	}
	v.used[p.Nonce] = true
	return acct, nil
}

type rig struct {
	srv *httptest.Server
	api *Server
	ver *fakeVerifier
}

func newRig(t *testing.T, mut func(*Server)) *rig {
	t.Helper()
	quiet := slog.New(slog.NewTextHandler(io.Discard, nil))
	ver := &fakeVerifier{}
	s := New(&Server{Sessions: &identity.Sessions{Secret: []byte(strings.Repeat("k", 32)), TTL: time.Hour}, Verifier: ver, Log: quiet})
	if mut != nil {
		mut(s)
	}
	srv := httptest.NewServer(s.Handler())
	t.Cleanup(srv.Close)
	return &rig{srv: srv, api: s, ver: ver}
}

func (r *rig) do(t *testing.T, method, path, token string, body any) (int, map[string]any) {
	t.Helper()
	var rd io.Reader
	switch b := body.(type) {
	case nil:
	case string:
		rd = strings.NewReader(b)
	default:
		raw, _ := json.Marshal(b)
		rd = bytes.NewReader(raw)
	}
	req, _ := http.NewRequest(method, r.srv.URL+Prefix+path, rd)
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	defer resp.Body.Close()
	var out map[string]any
	raw, _ := io.ReadAll(resp.Body)
	_ = json.Unmarshal(raw, &out)
	return resp.StatusCode, out
}

func (r *rig) login(t *testing.T, acct string) string {
	t.Helper()
	code, out := r.do(t, "POST", "/session", "", map[string]any{"proof": map[string]string{
		"authorization": "Bearer x", "nonce": fmt.Sprintf("good-%s", acct), "timestamp": "1", "signature": "s"}})
	if code != 200 {
		t.Fatalf("session: %d %v", code, out)
	}
	return out["token"].(string)
}

func errCode(out map[string]any) string {
	if e, ok := out["error"].(map[string]any); ok {
		s, _ := e["code"].(string)
		return s
	}
	return ""
}

func TestHealthNeedsNoSession(t *testing.T) {
	r := newRig(t, nil)
	code, out := r.do(t, "GET", "/health", "", nil)
	if code != 200 || out["status"] != "ok" {
		t.Fatalf("%d %v", code, out)
	}
}

func TestSessionAcceptsAProofOnceAndTheTokenWorks(t *testing.T) {
	r := newRig(t, nil)
	tok := r.login(t, acctA)
	if code, _ := r.do(t, "GET", "/payments/bale", tok, nil); code != 200 {
		t.Fatalf("the session must be accepted: %d", code)
	}
	// The same proof again is a replay.
	code, out := r.do(t, "POST", "/session", "", map[string]any{"proof": map[string]string{
		"authorization": "Bearer x", "nonce": "good-" + acctA, "timestamp": "1", "signature": "s"}})
	if code != 401 || errCode(out) != "invalid_proof" {
		t.Fatalf("a replayed proof must be refused: %d %v", code, out)
	}
	if code, out := r.do(t, "POST", "/session", "", "{not json"); code != 400 {
		t.Fatalf("%d %v", code, out)
	}
}

func TestSessionReportsAnUnreachableNodeAndHonoursTheAllowList(t *testing.T) {
	r := newRig(t, nil)
	r.ver.down = true
	if code, out := r.do(t, "POST", "/session", "", map[string]any{"proof": map[string]string{"authorization": "a", "nonce": "good-" + acctA, "timestamp": "1", "signature": "s"}}); code != 502 || errCode(out) != "node_unreachable" {
		t.Fatalf("%d %v", code, out)
	}
	only := newRig(t, func(s *Server) { s.Allowed = map[string]bool{acctA: true} })
	only.login(t, acctA)
	if code, out := only.do(t, "POST", "/session", "", map[string]any{"proof": map[string]string{"authorization": "a", "nonce": "good-" + acctB, "timestamp": "1", "signature": "s"}}); code != 403 || errCode(out) != "forbidden" {
		t.Fatalf("an account outside the allow list must not get a session: %d %v", code, out)
	}
}

func TestSessionAttemptsAreRateLimited(t *testing.T) {
	r := newRig(t, nil)
	var last int
	for i := 0; i < 40; i++ {
		last, _ = r.do(t, "POST", "/session", "", map[string]any{"proof": map[string]string{"authorization": "a", "nonce": fmt.Sprintf("bad-%d", i), "timestamp": "1", "signature": "s"}})
	}
	if last != 429 {
		t.Fatalf("hammering sign-in must be limited, last status %d", last)
	}
}

func TestEveryRouteButHealthAndSessionNeedsASession(t *testing.T) {
	r := newRig(t, nil)
	for _, rt := range r.api.routes() {
		if rt.pattern == "GET /health" || rt.pattern == "POST /session" {
			continue
		}
		method, path, _ := strings.Cut(rt.pattern, " ")
		path = strings.NewReplacer("{id}", "p1").Replace(path)
		code, out := r.do(t, method, path, "", nil)
		if code != 401 {
			t.Errorf("%s answered %d without a session: %v", rt.pattern, code, out)
		}
		if code, _ := r.do(t, method, path, "forged.token", nil); code != 401 {
			t.Errorf("%s accepted a forged token (%d)", rt.pattern, code)
		}
	}
}

// The gateway no longer serves messengers: those are the Decillion node's `messenger` actions.
func TestNoMessengerRoutesAreServedAnyMore(t *testing.T) {
	r := newRig(t, nil)
	tok := r.login(t, acctA)
	for _, p := range []string{"/chats", "/platforms", "/plugins", "/events", "/media/x", "/logins"} {
		if code, _ := r.do(t, "GET", p, tok, nil); code != 404 {
			t.Errorf("GET %s answered %d, want 404", p, code)
		}
	}
}
