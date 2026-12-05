package utils

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"google.golang.org/api/idtoken"
)

type GoogleUserInfo struct {
	GoogleSub string
	Email     string
	Name      string
}

func VerifyGoogleIDToken(
	ctx context.Context,
	token string,
	clientID string,
) (*GoogleUserInfo, error) {
	token = strings.TrimSpace(token)
	clientID = strings.TrimSpace(clientID)

	if token == "" {
		return nil, errors.New("Google ID token is required")
	}

	if clientID == "" {
		return nil, errors.New("Google Client ID is not configured")
	}

	payload, err := idtoken.Validate(ctx, token, clientID)
	if err != nil {
		return nil, fmt.Errorf("Google ID token verification failed: %w", err)
	}

	sub, ok := payload.Claims["sub"].(string)
	if !ok || strings.TrimSpace(sub) == "" {
		return nil, errors.New("Google token does not contain a valid subject")
	}

	email, ok := payload.Claims["email"].(string)
	if !ok || strings.TrimSpace(email) == "" {
		return nil, errors.New("Google token does not contain a valid email")
	}

	emailVerified, ok := payload.Claims["email_verified"].(bool)
	if !ok || !emailVerified {
		return nil, errors.New("Google email is not verified")
	}

	name, _ := payload.Claims["name"].(string)

	return &GoogleUserInfo{
		GoogleSub: sub,
		Email:     strings.ToLower(strings.TrimSpace(email)),
		Name:      strings.TrimSpace(name),
	}, nil
}
