package config

import (
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
)

func TestGetEnv(t *testing.T) {
	assert.Equal(t, "default", getEnv("NONEXISTENT_KEY", "default"))
}

func TestGetEnvInt(t *testing.T) {
	assert.Equal(t, 42, getEnvInt("NONEXISTENT_KEY", 42))
}

func TestGetEnvFloat(t *testing.T) {
	assert.Equal(t, 3.14, getEnvFloat("NONEXISTENT_KEY", 3.14))
}

func TestGetEnvDuration(t *testing.T) {
	assert.Equal(t, 5*time.Second, getEnvDuration("NONEXISTENT_KEY", 5*time.Second))
}

func TestParseCSV(t *testing.T) {
	assert.Equal(t, []string{"a", "b", "c"}, parseCSV("a,b,c"))
	assert.Equal(t, []string{"a", "b"}, parseCSV("a, b"))
	assert.Equal(t, []string{}, parseCSV(""))
}
