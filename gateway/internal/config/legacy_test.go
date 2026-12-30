package config

import (
	"reflect"
	"testing"
)

func TestImportLegacyEnv(t *testing.T) {
	env := map[string]string{"TOOTI_SERVER_NAME": "new.example", "TOOTI_EMPTY": " "}
	lookup := func(k string) (string, bool) { v, ok := env[k]; return v, ok }
	set := func(k, v string) error { env[k] = v; return nil }
	copied := importLegacyEnv([]string{
		"ASEMAN_BALE_BOT_TOKEN=123:abc",  // copied
		"ASEMAN_SERVER_NAME=old.example", // TOOTI_ already set: kept
		"ASEMAN_EMPTY=value",             // TOOTI_ is blank: replaced
		"ASEMAN_BLANK= ",                 // nothing to copy
		"OTHER=x",
	}, lookup, set)
	if want := []string{"ASEMAN_BALE_BOT_TOKEN", "ASEMAN_EMPTY"}; !reflect.DeepEqual(copied, want) {
		t.Fatalf("copied %v, want %v", copied, want)
	}
	if env["TOOTI_BALE_BOT_TOKEN"] != "123:abc" || env["TOOTI_SERVER_NAME"] != "new.example" || env["TOOTI_EMPTY"] != "value" {
		t.Fatalf("env = %v", env)
	}
	if _, ok := env["TOOTI_BLANK"]; ok {
		t.Fatal("a blank legacy value must not be copied")
	}
}
