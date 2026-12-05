package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"os"
	"strings"
	"time"

	"lab-man-app/backend/internal/database"
	"lab-man-app/backend/internal/handlers"
	"lab-man-app/backend/internal/middleware"
	"lab-man-app/backend/internal/repositories"
	"lab-man-app/backend/internal/routes"
	"lab-man-app/backend/internal/services"
	"lab-man-app/backend/internal/utils"

	"github.com/gin-gonic/gin"
	"github.com/joho/godotenv"
)

func main() {
	// 1. Load environment configuration.
	if err := godotenv.Load(); err != nil && !errors.Is(err, os.ErrNotExist) {
		log.Fatal("Failed to load .env file: ", err)
	}

	port := os.Getenv("PORT")
	mongoURI := os.Getenv("MONGODB_URI")
	databaseName := os.Getenv("MONGODB_DATABASE")
	jwtSecret := os.Getenv("JWT_SECRET")

	if port == "" {
		port = "8080"
	}

	if mongoURI == "" || databaseName == "" {
		log.Fatal("MongoDB configuration is missing")
	}

	if jwtSecret == "" {
		log.Fatal("JWT_SECRET is missing")
	}

	// 2. Connect to MongoDB.
	client, db, err := database.ConnectMongoDB(mongoURI, databaseName)
	if err != nil {
		log.Fatal("MongoDB connection failed: ", err)
	}

	defer func() {
		ctx, cancel := context.WithTimeout(
			context.Background(),
			5*time.Second,
		)
		defer cancel()

		if err := client.Disconnect(ctx); err != nil {
			log.Println("MongoDB disconnect error:", err)
		}
	}()

	// 3. Initialize repositories.
	userRepository := repositories.NewUserRepository(db)
	refreshRepository := repositories.NewRefreshSessionRepository(db)
	testRepository := repositories.NewTestRepository(db)
	patientRepository := repositories.NewPatientRepository(db)
	billRepository := repositories.NewBillRepository(db)
	reportRepository := repositories.NewReportRepository(db)
	dashboardRepository := repositories.NewDashboardRepository(db)
	reportDownloadRepository := repositories.NewReportDownloadRepository(db)

	refreshIndexCtx, cancelRefreshIndex := context.WithTimeout(context.Background(), 10*time.Second)
	if err := refreshRepository.EnsureIndexes(refreshIndexCtx); err != nil {
		cancelRefreshIndex()
		log.Fatal("Failed to create refresh session indexes: ", err)
	}
	cancelRefreshIndex()

	// 4. Create MongoDB indexes.
	userIndexCtx, cancelUserIndex := context.WithTimeout(
		context.Background(), 10*time.Second,
	)
	if err := userRepository.EnsureIndexes(userIndexCtx); err != nil {
		cancelUserIndex()
		log.Fatal("Failed to create user indexes: ", err)
	}
	cancelUserIndex()

	testIndexCtx, cancelTestIndex := context.WithTimeout(
		context.Background(), 10*time.Second,
	)
	if err := testRepository.EnsureIndexes(testIndexCtx); err != nil {
		cancelTestIndex()
		log.Fatal("Failed to create test indexes: ", err)
	}
	cancelTestIndex()

	patientIndexCtx, cancelPatientIndex := context.WithTimeout(
		context.Background(), 10*time.Second,
	)
	if err := patientRepository.EnsureIndexes(patientIndexCtx); err != nil {
		cancelPatientIndex()
		log.Fatal("Failed to create patient indexes: ", err)
	}
	cancelPatientIndex()

	billIndexCtx, cancelBillIndex := context.WithTimeout(
		context.Background(), 10*time.Second,
	)
	if err := billRepository.EnsureIndexes(billIndexCtx); err != nil {
		cancelBillIndex()
		log.Fatal("Failed to create bill indexes: ", err)
	}
	cancelBillIndex()

	reportIndexCtx, cancelReportIndex := context.WithTimeout(
		context.Background(), 10*time.Second,
	)
	if err := reportRepository.EnsureIndexes(reportIndexCtx); err != nil {
		cancelReportIndex()
		log.Fatal("Failed to create report indexes: ", err)
	}
	cancelReportIndex()

	reportDownloadIndexCtx, cancelReportDownloadIndex := context.WithTimeout(
		context.Background(),
		10*time.Second,
	)
	if err := reportDownloadRepository.EnsureIndexes(reportDownloadIndexCtx); err != nil {
		cancelReportDownloadIndex()
		log.Fatal("Failed to create report download indexes: ", err)
	}
	cancelReportDownloadIndex()

	// 5. Initialize services.
	authService := services.NewAuthService(
		userRepository,
		refreshRepository,
		jwtSecret,
	)

	// Configure email and Google authentication.
	mailer, err := utils.NewMailerFromEnv()
	if err != nil {
		log.Fatal("Failed to initialize email service: ", err)
	}

	staffActivationURL := os.Getenv("STAFF_ACTIVATION_URL")
	if strings.TrimSpace(staffActivationURL) == "" {
		staffActivationURL = os.Getenv("FRONTEND_URL")
	}
	authService.ConfigureAuthFeatures(
		mailer,
		os.Getenv("GOOGLE_CLIENT_ID"),
		staffActivationURL,
	)

	testService := services.NewTestService(testRepository)

	patientService := services.NewPatientService(
		patientRepository,
	)

	// ReportService is initialized first because BillService depends on it.
	reportService := services.NewReportService(
		reportRepository,
		billRepository,
		testRepository,
		patientRepository,
	)

	billService := services.NewBillService(
		billRepository,
		patientRepository,
		testRepository,
		reportService,
	)

	reportDownloadService := services.NewReportDownloadService(
		reportRepository,
		reportDownloadRepository,
	)

	dashboardService := services.NewDashboardService(
		dashboardRepository,
	)

	profileService := services.NewProfileService(userRepository)

	// 6. Initialize HTTP handlers.
	authHandler := handlers.NewAuthHandler(authService)
	testHandler := handlers.NewTestHandler(testService)
	patientHandler := handlers.NewPatientHandler(patientService)
	billHandler := handlers.NewBillHandler(billService)
	reportHandler := handlers.NewReportHandler(reportService)
	dashboardHandler := handlers.NewDashboardHandler(dashboardService)
	profileHandler := handlers.NewProfileHandler(profileService)

	reportDownloadHandler := handlers.NewReportDownloadHandler(
		reportDownloadService,
	)

	// 7. Configure Gin and register routes.
	gin.SetMode(gin.ReleaseMode)

	router := gin.New()
	router.Use(gin.Logger(), gin.Recovery())
	router.Use(middleware.CORSMiddleware(os.Getenv("FRONTEND_URL"), os.Getenv("CORS_ALLOWED_ORIGINS")))

	routes.SetupRoutes(
		router,
		authHandler,
		testHandler,
		patientHandler,
		billHandler,
		reportHandler,
		reportDownloadHandler,
		dashboardHandler,
		profileHandler,
		jwtSecret,
	)

	// 8. Start the HTTP server.
	fmt.Println()
	fmt.Println("========================================")
	fmt.Println("     LABORATORY MANAGEMENT API")
	fmt.Println("========================================")
	fmt.Println("  Status   : RUNNING")
	fmt.Println("  Database :", db.Name())
	fmt.Println("  Server   : http://localhost:" + port)
	fmt.Println("========================================")
	fmt.Println()

	if err := router.Run(":" + port); err != nil {
		log.Println("Server startup failed: ", err)
	}
}
