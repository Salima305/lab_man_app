package validators

import (
	"net/mail"
	"strings"
	"unicode"
)

func ValidateLoginInput(email string, password string) map[string]string {
	errors := make(map[string]string)

	email = strings.TrimSpace(email)

	if email == "" {
		errors["email"] = "Email is required"
	} else {
		parsedEmail, err := mail.ParseAddress(email)

		if err != nil || parsedEmail.Address != email {
			errors["email"] = "Please enter a valid email address"
		}
	}

	if password == "" {
		errors["password"] = "Password is required"
	} else if len([]byte(password)) > 72 {
		errors["password"] = "Password cannot exceed 72 bytes"
	}

	return errors
}

func ValidateNewPassword(password string) map[string]string {
	errors := make(map[string]string)

	if password == "" {
		errors["password"] = "Password is required"
		return errors
	}

	if len([]byte(password)) < 8 {
		errors["password"] = "Password must contain at least 8 bytes"
	}

	if len([]byte(password)) > 72 {
		errors["password"] = "Password cannot exceed 72 bytes"
	}

	hasUppercase := false
	hasLowercase := false
	hasNumber := false
	hasSpecial := false
	hasWhitespace := false

	for _, character := range password {
		switch {
		case character >= 'A' && character <= 'Z':
			hasUppercase = true
		case character >= 'a' && character <= 'z':
			hasLowercase = true
		case character >= '0' && character <= '9':
			hasNumber = true
		case unicode.IsSpace(character):
			hasWhitespace = true
		default:
			hasSpecial = true
		}
	}

	if !hasUppercase {
		errors["uppercase"] = "Password must contain at least one uppercase letter"
	}

	if !hasLowercase {
		errors["lowercase"] = "Password must contain at least one lowercase letter"
	}

	if !hasNumber {
		errors["number"] = "Password must contain at least one number"
	}

	if !hasSpecial {
		errors["special"] = "Password must contain at least one special character"
	}

	if hasWhitespace {
		errors["whitespace"] = "Password cannot contain spaces"
	}

	return errors
}

func ValidateEmail(email string) map[string]string {
	errors := make(map[string]string)

	email = strings.TrimSpace(email)

	if email == "" {
		errors["email"] = "Email is required"
		return errors
	}

	parsedEmail, err := mail.ParseAddress(email)
	if err != nil || parsedEmail.Address != email {
		errors["email"] = "Please enter a valid email address"
	}

	return errors
}

func ValidateOTP(otp string) map[string]string {
	errors := make(map[string]string)

	if len(otp) != 6 {
		errors["otp"] = "OTP must contain exactly 6 digits"
		return errors
	}

	for _, character := range otp {
		if character < '0' || character > '9' {
			errors["otp"] = "OTP must contain only digits"
			return errors
		}
	}

	return errors
}

func ValidateInvitationToken(token string) map[string]string {
	errors := make(map[string]string)

	token = strings.TrimSpace(token)

	if token == "" {
		errors["token"] = "Invitation token is required"
	} else if len(token) > 256 {
		errors["token"] = "Invalid invitation token"
	}

	return errors
}

func ValidateGoogleIDToken(token string) map[string]string {
	errors := make(map[string]string)

	token = strings.TrimSpace(token)

	if token == "" {
		errors["idToken"] = "Google ID token is required"
	} else if len(token) > 4096 {
		errors["idToken"] = "Invalid Google ID token"
	}

	return errors
}
