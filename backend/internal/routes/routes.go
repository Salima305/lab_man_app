package routes

import (
	"lab-man-app/backend/internal/handlers"
	"lab-man-app/backend/internal/middleware"
	"lab-man-app/backend/internal/models"

	"github.com/gin-gonic/gin"
)

func SetupRoutes(
	router *gin.Engine,
	authHandler *handlers.AuthHandler,
	testHandler *handlers.TestHandler,
	patientHandler *handlers.PatientHandler,
	billHandler *handlers.BillHandler,
	reportHandler *handlers.ReportHandler,
	reportDownloadHandler *handlers.ReportDownloadHandler,
	dashboardHandler *handlers.DashboardHandler,
	profileHandler *handlers.ProfileHandler,
	jwtSecret string,
) {
	router.GET("/api/health", handlers.HealthCheck)

	// Public authentication routes
	authRoutes := router.Group("/api/auth")
	{
		authRoutes.POST("/login", authHandler.Login)
		authRoutes.POST("/refresh", authHandler.Refresh)
		authRoutes.POST("/logout", authHandler.Logout)
		authRoutes.POST("/activate-staff", authHandler.ActivateStaff)
		authRoutes.POST("/forgot-password", authHandler.ForgotPassword)
		authRoutes.POST("/reset-password", authHandler.ResetPassword)
		authRoutes.POST("/google", authHandler.GoogleLogin)
	}

	// Protected routes for Admin and Staff
	protectedRoutes := router.Group("/api")
	protectedRoutes.Use(middleware.AuthMiddleware(jwtSecret))
	{
		protectedRoutes.GET("/profile", profileHandler.GetProfile)
		protectedRoutes.PATCH("/profile", profileHandler.UpdateProfile)

		// Both Admin and Staff can view laboratory tests
		protectedRoutes.GET("/tests", testHandler.GetTests)
		protectedRoutes.POST("/patients", patientHandler.CreatePatient)
		protectedRoutes.GET("/patients/search", patientHandler.SearchPatients)
		protectedRoutes.POST("/bills", billHandler.CreateBill)
		protectedRoutes.GET("/bills", billHandler.GetBills)
		protectedRoutes.POST(
			"/bills/:billId/reports/initialize",
			reportHandler.InitializeReports,
		)

		protectedRoutes.GET("/reports", reportHandler.GetReports)
		protectedRoutes.GET("/reports/:id", reportHandler.GetReport)
		protectedRoutes.PATCH("/reports/:id", reportHandler.UpdateReport)
		// Admin and Staff can generate links for completed reports.
		protectedRoutes.POST(
			"/reports/:id/download-link",
			reportDownloadHandler.CreateDownloadLink,
		)
	}
	// Public download route protected by a secure, expiring token.
	router.GET(
		"/api/report-downloads/:token",
		reportDownloadHandler.DownloadReportPDF,
	)

	// Admin-only routes
	adminRoutes := router.Group("/api/admin")
	adminRoutes.Use(
		middleware.AuthMiddleware(jwtSecret),
		middleware.RequireRoles(models.RoleAdmin),
	)
	{
		adminRoutes.POST("/staff", authHandler.CreateStaff)
		adminRoutes.POST("/tests", testHandler.CreateTest)
		adminRoutes.PUT("/tests/:id", testHandler.UpdateTest)
		adminRoutes.DELETE("/tests/:id", testHandler.DeleteTest)
		adminRoutes.GET(
			"/dashboard",
			dashboardHandler.GetDashboard,
		)
		adminRoutes.GET(
			"/dashboard/pdf",
			dashboardHandler.DownloadDashboardPDF,
		)
	}
}
