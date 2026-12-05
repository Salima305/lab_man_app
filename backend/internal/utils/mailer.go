package utils

import (
	"bytes"
	"context"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"html"
	"mime"
	"mime/multipart"
	"mime/quotedprintable"
	"net/http"
	"net/mail"
	"net/textproto"
	"net/url"
	"os"
	"strings"
	"sync"
	"time"
)

const (
	googleTokenURL = "https://oauth2.googleapis.com/token"
	gmailSendURL   = "https://gmail.googleapis.com/gmail/v1/users/me/messages/send"
)

type Mailer struct {
	clientID     string
	clientSecret string
	refreshToken string
	from         string
	httpClient   *http.Client

	tokenMu     sync.Mutex
	accessToken string
	tokenExpiry time.Time
}

func NewMailerFromEnv() (*Mailer, error) {
	clientID := strings.TrimSpace(os.Getenv("GMAIL_OAUTH_CLIENT_ID"))
	clientSecret := strings.TrimSpace(os.Getenv("GMAIL_OAUTH_CLIENT_SECRET"))
	refreshToken := strings.TrimSpace(os.Getenv("GMAIL_REFRESH_TOKEN"))
	from := strings.TrimSpace(os.Getenv("GMAIL_FROM"))

	if clientID == "" || clientSecret == "" || refreshToken == "" || from == "" {
		return nil, fmt.Errorf("Gmail API configuration is incomplete")
	}

	parsedFrom, err := mail.ParseAddress(from)
	if err != nil {
		return nil, fmt.Errorf("GMAIL_FROM is invalid")
	}

	return &Mailer{
		clientID:     clientID,
		clientSecret: clientSecret,
		refreshToken: refreshToken,
		from:         parsedFrom.String(),
		httpClient:   &http.Client{Timeout: 20 * time.Second},
	}, nil
}

func (m *Mailer) SendStaffInvitation(
	to string,
	name string,
	invitationLink string,
) error {
	subject := "Activate your LabFlow Staff account"

	textBody := fmt.Sprintf(
		"Hello %s,\n\n"+
			"An Admin has invited you to join LabFlow as Staff.\n\n"+
			"Activate your account using this link:\n%s\n\n"+
			"This invitation expires in 24 hours.\n"+
			"If you were not expecting this invitation, ignore this email.\n",
		name,
		invitationLink,
	)

	safeName := html.EscapeString(name)
	safeLink := html.EscapeString(invitationLink)
	htmlBody := fmt.Sprintf(`
<!DOCTYPE html>
<html>
<body style="font-family: Arial, sans-serif; color: #222;">
	<div style="max-width: 560px; margin: 30px auto; padding: 28px;
	            border: 1px solid #e5e7eb; border-radius: 12px;">
		<h2>Welcome to LabFlow</h2>
		<p>Hello %s,</p>
		<p>An Admin has invited you to join LabFlow as a Staff member.</p>
		<p>Click the button below to activate your account and create your password.</p>
		<p style="margin: 28px 0;">
			<a href="%s"
			   style="background-color: #2563eb; color: #ffffff;
			          padding: 13px 24px; text-decoration: none;
			          border-radius: 6px; display: inline-block;">
				Activate Staff Account
			</a>
		</p>
		<p style="font-size: 13px; color: #666;">
			If the button does not open, use this link:<br>
			<a href="%s">%s</a>
		</p>
		<p>This invitation expires in 24 hours.</p>
		<p style="font-size: 13px; color: #666;">
			If you were not expecting this invitation, you can ignore this email.
		</p>
	</div>
</body>
</html>`, safeName, safeLink, safeLink, safeLink)

	return m.sendHTML(to, subject, textBody, htmlBody)
}

func (m *Mailer) SendPasswordResetOTP(
	to string,
	name string,
	otp string,
) error {
	subject := "LabFlow password reset code"
	body := fmt.Sprintf(
		"Hello %s,\n\n"+
			"Your LabFlow password reset code is: %s\n\n"+
			"This code expires in 5 minutes.\n"+
			"If you did not request a password reset, you can ignore this email.\n",
		name,
		otp,
	)

	return m.sendMessage(to, subject, body, "")
}

func (m *Mailer) sendHTML(
	to string,
	subject string,
	textBody string,
	htmlBody string,
) error {
	return m.sendMessage(to, subject, textBody, htmlBody)
}

func (m *Mailer) sendMessage(
	to string,
	subject string,
	textBody string,
	htmlBody string,
) error {
	parsedTo, err := mail.ParseAddress(to)
	if err != nil {
		return fmt.Errorf("recipient email is invalid")
	}

	message, err := buildMIMEMessage(m.from, parsedTo.String(), subject, textBody, htmlBody)
	if err != nil {
		return fmt.Errorf("failed to build email message: %w", err)
	}

	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	defer cancel()

	token, err := m.getAccessToken(ctx)
	if err != nil {
		return err
	}

	requestBody, err := json.Marshal(struct {
		Raw string `json:"raw"`
	}{Raw: base64.RawURLEncoding.EncodeToString(message)})
	if err != nil {
		return fmt.Errorf("failed to encode email request")
	}

	request, err := http.NewRequestWithContext(
		ctx,
		http.MethodPost,
		gmailSendURL,
		bytes.NewReader(requestBody),
	)
	if err != nil {
		return fmt.Errorf("failed to create Gmail API request")
	}
	request.Header.Set("Authorization", "Bearer "+token)
	request.Header.Set("Content-Type", "application/json")

	response, err := m.httpClient.Do(request)
	if err != nil {
		return fmt.Errorf("Gmail API request failed: %w", err)
	}
	defer response.Body.Close()

	if response.StatusCode < http.StatusOK || response.StatusCode >= http.StatusMultipleChoices {
		return fmt.Errorf("Gmail API returned HTTP status %d", response.StatusCode)
	}

	return nil
}

func (m *Mailer) getAccessToken(ctx context.Context) (string, error) {
	m.tokenMu.Lock()
	defer m.tokenMu.Unlock()

	if m.accessToken != "" && time.Now().Before(m.tokenExpiry) {
		return m.accessToken, nil
	}

	form := url.Values{
		"client_id":     {m.clientID},
		"client_secret": {m.clientSecret},
		"refresh_token": {m.refreshToken},
		"grant_type":    {"refresh_token"},
	}
	request, err := http.NewRequestWithContext(
		ctx,
		http.MethodPost,
		googleTokenURL,
		strings.NewReader(form.Encode()),
	)
	if err != nil {
		return "", fmt.Errorf("failed to create Google token request")
	}
	request.Header.Set("Content-Type", "application/x-www-form-urlencoded")

	response, err := m.httpClient.Do(request)
	if err != nil {
		return "", fmt.Errorf("Google token request failed: %w", err)
	}
	defer response.Body.Close()

	if response.StatusCode < http.StatusOK || response.StatusCode >= http.StatusMultipleChoices {
		return "", fmt.Errorf("Google token endpoint returned HTTP status %d", response.StatusCode)
	}

	var tokenResponse struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int64  `json:"expires_in"`
	}
	if err := json.NewDecoder(response.Body).Decode(&tokenResponse); err != nil {
		return "", fmt.Errorf("Google token response was invalid")
	}
	if tokenResponse.AccessToken == "" || tokenResponse.ExpiresIn <= 0 {
		return "", fmt.Errorf("Google token response was incomplete")
	}

	validFor := time.Duration(tokenResponse.ExpiresIn) * time.Second
	if validFor > time.Minute {
		validFor -= time.Minute
	}
	m.accessToken = tokenResponse.AccessToken
	m.tokenExpiry = time.Now().Add(validFor)

	return m.accessToken, nil
}

func buildMIMEMessage(
	from string,
	to string,
	subject string,
	textBody string,
	htmlBody string,
) ([]byte, error) {
	var body bytes.Buffer
	writer := multipart.NewWriter(&body)

	if err := writeMIMEPart(writer, "text/plain; charset=UTF-8", textBody); err != nil {
		return nil, err
	}
	if htmlBody != "" {
		if err := writeMIMEPart(writer, "text/html; charset=UTF-8", htmlBody); err != nil {
			return nil, err
		}
	}
	if err := writer.Close(); err != nil {
		return nil, err
	}

	var message bytes.Buffer
	fmt.Fprintf(&message, "From: %s\r\n", from)
	fmt.Fprintf(&message, "To: %s\r\n", to)
	fmt.Fprintf(&message, "Subject: %s\r\n", mime.QEncoding.Encode("UTF-8", subject))
	message.WriteString("MIME-Version: 1.0\r\n")
	contentType := mime.FormatMediaType("multipart/alternative", map[string]string{
		"boundary": writer.Boundary(),
	})
	fmt.Fprintf(&message, "Content-Type: %s\r\n\r\n", contentType)
	message.Write(body.Bytes())

	return message.Bytes(), nil
}

func writeMIMEPart(writer *multipart.Writer, contentType, content string) error {
	header := make(textproto.MIMEHeader)
	header.Set("Content-Type", contentType)
	header.Set("Content-Transfer-Encoding", "quoted-printable")
	part, err := writer.CreatePart(header)
	if err != nil {
		return err
	}
	quotedWriter := quotedprintable.NewWriter(part)
	if _, err := quotedWriter.Write([]byte(content)); err != nil {
		return err
	}
	return quotedWriter.Close()
}
