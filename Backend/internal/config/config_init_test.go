package config

import (
	"os"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestInit_SQLite(t *testing.T) {
	os.Setenv("DATABASE_URL", "file:test_init.db?cache=shared")
	os.Setenv("REDIS_HOST", "localhost")
	os.Setenv("REDIS_PORT", "6379")
	os.Setenv("JWT_SECRET", "test-secret")
	defer func() {
		os.Unsetenv("DATABASE_URL")
		os.Unsetenv("REDIS_HOST")
		os.Unsetenv("REDIS_PORT")
		os.Unsetenv("JWT_SECRET")
		os.Remove("test_init.db")
	}()

	Init()

	require.NotNil(t, DB)
	require.NotNil(t, Rdb)
	assert.NotNil(t, Cfg)
	assert.Equal(t, "test-secret", Cfg.JWTSecret)

	// Clean up
	DB = nil
	Rdb = nil
	Cfg = nil
}
