package queue

import (
	"strconv"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestWorker_ParseUserID(t *testing.T) {
	tests := []struct {
		input    string
		wantID   string
		wantUser uint
		wantErr  bool
	}{
		{"42:abc-123", "abc-123", 42, false},
		{"1:job-uuid", "job-uuid", 1, false},
		{"999:another-job", "another-job", 999, false},
		{"invalid", "", 0, true},
		{"abc:job", "", 0, true},
		{"0:job", "job", 0, false}, // "0" parses a uint(0) sin error
	}

	for _, tc := range tests {
		t.Run(tc.input, func(t *testing.T) {
			id := tc.input
			userID := id
			if idx := indexColon(id); idx >= 0 {
				userID = id[:idx]
				id = id[idx+1:]
			}

			userIDUint, err := strconv.ParseUint(userID, 10, 32)
			if tc.wantErr {
				assert.Error(t, err)
				return
			}
			require.NoError(t, err)
			assert.Equal(t, tc.wantUser, uint(userIDUint))
			assert.Equal(t, tc.wantID, id)
		})
	}
}

func indexColon(s string) int {
	for i, r := range s {
		if r == ':' {
			return i
		}
	}
	return -1
}