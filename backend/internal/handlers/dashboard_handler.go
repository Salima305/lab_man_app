package handlers

import (
	"fmt"
	"net/http"
	"time"

	"lab-man-app/backend/internal/services"

	"github.com/gin-gonic/gin"
)

type DashboardHandler struct {
	service *services.DashboardService
}

func NewDashboardHandler(
	service *services.DashboardService,
) *DashboardHandler {
	return &DashboardHandler{
		service: service,
	}
}

// getDateRange reads and validates the dashboard reporting period.
// The returned end date is exclusive.
func getDateRange(c *gin.Context) (time.Time, time.Time, error) {
	location, err := time.LoadLocation("Asia/Kolkata")
	if err != nil {
		return time.Time{}, time.Time{}, fmt.Errorf(
			"load reporting timezone: %w",
			err,
		)
	}

	startValue := c.Query("startDate")
	endValue := c.Query("endDate")

	if startValue == "" && endValue == "" {
		now := time.Now().In(location)

		start := time.Date(
			now.Year(),
			now.Month(),
			now.Day(),
			0, 0, 0, 0,
			location,
		)

		return start, start.AddDate(0, 0, 1), nil
	}

	if startValue == "" || endValue == "" {
		return time.Time{}, time.Time{}, fmt.Errorf(
			"both startDate and endDate are required",
		)
	}

	start, err := time.ParseInLocation(
		"2006-01-02",
		startValue,
		location,
	)
	if err != nil {
		return time.Time{}, time.Time{}, fmt.Errorf(
			"invalid startDate; use YYYY-MM-DD format",
		)
	}

	end, err := time.ParseInLocation(
		"2006-01-02",
		endValue,
		location,
	)
	if err != nil {
		return time.Time{}, time.Time{}, fmt.Errorf(
			"invalid endDate; use YYYY-MM-DD format",
		)
	}

	if end.Before(start) {
		return time.Time{}, time.Time{}, fmt.Errorf(
			"endDate cannot be earlier than startDate",
		)
	}

	// Include the complete selected end date.
	end = end.AddDate(0, 0, 1)

	return start, end, nil
}

// GetDashboard returns the dashboard summary as JSON.
func (h *DashboardHandler) GetDashboard(c *gin.Context) {
	startDate, endDate, err := getDateRange(c)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": err.Error(),
		})
		return
	}

	summary, err := h.service.GetDashboard(
		c.Request.Context(),
		startDate,
		endDate,
	)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Failed to retrieve dashboard data",
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "Dashboard data retrieved successfully",
		"data":    summary,
	})
}

// DownloadDashboardPDF generates and downloads the dashboard PDF.
func (h *DashboardHandler) DownloadDashboardPDF(c *gin.Context) {
	startDate, endDate, err := getDateRange(c)
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": err.Error(),
		})
		return
	}

	summary, err := h.service.GetDashboard(
		c.Request.Context(),
		startDate,
		endDate,
	)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Failed to retrieve dashboard data",
		})
		return
	}

	pdfBytes, err := services.GenerateDashboardPDF(
		summary,
		startDate,
		endDate,
	)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Failed to generate dashboard PDF",
		})
		return
	}

	filename := fmt.Sprintf(
		"dashboard-summary-%s-to-%s.pdf",
		startDate.Format("2006-01-02"),
		endDate.AddDate(0, 0, -1).Format("2006-01-02"),
	)

	c.Header("Content-Disposition", fmt.Sprintf(
		"attachment; filename=%q",
		filename,
	))
	c.Header("Cache-Control", "no-store")

	c.Data(
		http.StatusOK,
		"application/pdf",
		pdfBytes,
	)
}
