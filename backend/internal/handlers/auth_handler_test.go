package handlers

import (
	"errors"
	"fmt"
	"net/http"
	"testing"

	"lab-man-app/backend/internal/services"
)

func TestActivationErrorStatus(t *testing.T) {
	tests := []struct {
		name string
		err  error
		want int
	}{
		{
			name: "invalid invitation is a client error",
			err:  services.ErrInvalidInvitation,
			want: http.StatusBadRequest,
		},
		{
			name: "wrapped invalid invitation is a client error",
			err:  fmt.Errorf("activation failed: %w", services.ErrInvalidInvitation),
			want: http.StatusBadRequest,
		},
		{
			name: "database error is a server error",
			err:  errors.New("database unavailable"),
			want: http.StatusInternalServerError,
		},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := activationErrorStatus(test.err); got != test.want {
				t.Fatalf("activationErrorStatus() = %d, want %d", got, test.want)
			}
		})
	}
}
