package utils

import (
	"fmt"
	"html"
	"mime"
	"net/mail"
	"net/smtp"
	"os"
	"strconv"
	"strings"
)

type Mailer struct {
	host     string
	port     string
	username string
	password string
	from     string
}

func NewMailerFromEnv() (*Mailer, error) {
	host := strings.TrimSpace(os.Getenv("SMTP_HOST"))
	port := strings.TrimSpace(os.Getenv("SMTP_PORT"))
	username := strings.TrimSpace(os.Getenv("SMTP_USERNAME"))
	password := strings.TrimSpace(os.Getenv("SMTP_PASSWORD"))
	from := strings.TrimSpace(os.Getenv("SMTP_FROM"))

	if host == "" || port == "" || username == "" || password == "" || from == "" {
		return nil, fmt.Errorf("SMTP configuration is incomplete")
	}

	if _, err := strconv.Atoi(port); err != nil {
		return nil, fmt.Errorf("SMTP_PORT must be a valid port number")
	}

	parsedFrom, err := mail.ParseAddress(from)
	if err != nil {
		return nil, fmt.Errorf("SMTP_FROM is invalid")
	}

	return &Mailer{
		host:     host,
		port:     port,
		username: username,
		password: password,
		from:     parsedFrom.Address,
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

	return m.send(to, subject, body)
}

func (m *Mailer) send(
	to string,
	subject string,
	body string,
) error {
	return m.sendMessage(to, subject, body)
}

func (m *Mailer) sendHTML(
	to string,
	subject string,
	textBody string,
	htmlBody string,
) error {
	parsedTo, err := mail.ParseAddress(to)
	if err != nil {
		return fmt.Errorf("recipient email is invalid")
	}

	boundary := "LabFlowAlternativeBoundary"

	message := []byte(
		"From: " + m.from + "\r\n" +
			"To: " + parsedTo.Address + "\r\n" +
			"Subject: " + mime.QEncoding.Encode("UTF-8", subject) + "\r\n" +
			"MIME-Version: 1.0\r\n" +
			"Content-Type: multipart/alternative; boundary=\"" + boundary + "\"\r\n" +
			"\r\n" +
			"--" + boundary + "\r\n" +
			"Content-Type: text/plain; charset=UTF-8\r\n" +
			"Content-Transfer-Encoding: 8bit\r\n\r\n" +
			textBody + "\r\n" +
			"--" + boundary + "\r\n" +
			"Content-Type: text/html; charset=UTF-8\r\n" +
			"Content-Transfer-Encoding: 8bit\r\n\r\n" +
			htmlBody + "\r\n" +
			"--" + boundary + "--\r\n",
	)

	return m.deliver(parsedTo.Address, message)
}

func (m *Mailer) sendMessage(
	to string,
	subject string,
	body string,
) error {
	parsedTo, err := mail.ParseAddress(to)
	if err != nil {
		return fmt.Errorf("recipient email is invalid")
	}

	message := []byte(
		"From: " + m.from + "\r\n" +
			"To: " + parsedTo.Address + "\r\n" +
			"Subject: " + mime.QEncoding.Encode("UTF-8", subject) + "\r\n" +
			"MIME-Version: 1.0\r\n" +
			"Content-Type: text/plain; charset=UTF-8\r\n\r\n" +
			body,
	)

	return m.deliver(parsedTo.Address, message)
}

func (m *Mailer) deliver(
	recipient string,
	message []byte,
) error {
	address := m.host + ":" + m.port

	auth := smtp.PlainAuth(
		"",
		m.username,
		m.password,
		m.host,
	)

	if err := smtp.SendMail(
		address,
		auth,
		m.from,
		[]string{recipient},
		message,
	); err != nil {
		return fmt.Errorf("failed to send email: %w", err)
	}

	return nil
}
