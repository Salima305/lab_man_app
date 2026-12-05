package main

import (
	"bufio"
	"context"
	"fmt"
	"os"
	"strings"
	"time"

	"lab-man-app/backend/internal/database"
	"lab-man-app/backend/internal/models"

	"github.com/joho/godotenv"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"golang.org/x/crypto/bcrypt"
	"golang.org/x/term"
)

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, "Admin creation failed:", err)
		os.Exit(1)
	}
}

func run() error {
	if err := godotenv.Load(); err != nil {
		return fmt.Errorf("failed to load .env file: %w", err)
	}
	fmt.Println("=== Create Initial Admin ===")

	reader := bufio.NewReader(os.Stdin)

	fmt.Print("Admin name: ")
	name, err := reader.ReadString('\n')
	if err != nil {
		return fmt.Errorf("failed to read name: %w", err)
	}
	name = strings.TrimSpace(name)

	fmt.Print("Admin email: ")
	email, err := reader.ReadString('\n')
	if err != nil {
		return fmt.Errorf("failed to read email: %w", err)
	}
	email = strings.ToLower(strings.TrimSpace(email))

	if name == "" || email == "" || !strings.Contains(email, "@") {
		return fmt.Errorf("valid name and email are required")
	}

	fmt.Print("Admin password: ")
	passwordBytes, err := term.ReadPassword(int(os.Stdin.Fd()))
	fmt.Println()
	if err != nil {
		return fmt.Errorf("failed to read password: %w", err)
	}
	password := string(passwordBytes)

	fmt.Print("Confirm password: ")
	confirmBytes, err := term.ReadPassword(int(os.Stdin.Fd()))
	fmt.Println()
	if err != nil {
		return fmt.Errorf("failed to confirm password: %w", err)
	}

	if password != string(confirmBytes) {
		return fmt.Errorf("passwords do not match")
	}

	if len(passwordBytes) < 8 || len(passwordBytes) > 72 {
		return fmt.Errorf("password must be between 8 and 72 bytes")
	}

	passwordHash, err := bcrypt.GenerateFromPassword(
		passwordBytes,
		bcrypt.DefaultCost,
	)
	if err != nil {
		return fmt.Errorf("failed to hash password: %w", err)
	}

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	mongoURI := os.Getenv("MONGODB_URI")
	databaseName := os.Getenv("MONGODB_DATABASE")

	if mongoURI == "" || databaseName == "" {
		return fmt.Errorf("MongoDB configuration is missing")
	}

	client, db, err := database.ConnectMongoDB(mongoURI, databaseName)
	if err != nil {
		return fmt.Errorf("MongoDB connection failed: %w", err)
	}
	defer func() {
		_ = client.Disconnect(context.Background())
	}()

	collection := db.Collection("users")

	count, err := collection.CountDocuments(ctx, map[string]interface{}{
		"role": models.RoleAdmin,
	})
	if err != nil {
		return fmt.Errorf("failed to check existing Admin: %w", err)
	}

	if count > 0 {
		return fmt.Errorf("an Admin account already exists")
	}

	_, err = collection.InsertOne(ctx, models.User{
		Name:         name,
		Email:        email,
		PasswordHash: string(passwordHash),
		Role:         models.RoleAdmin,
		IsActive:     true,
		CreatedAt:    time.Now(),
	})
	if err != nil {
		if mongo.IsDuplicateKeyError(err) {
			return fmt.Errorf("this email is already registered")
		}
		return fmt.Errorf("failed to create Admin: %w", err)
	}

	fmt.Println("\nAdmin account created successfully!")
	fmt.Println("Email:", email)
	fmt.Println("Role: admin")

	return nil
}
