package handlers

import (
	"errors"
	"net/http"
	"time"

	"lab-man-app/backend/internal/services"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
)

type ReportDownloadHandler struct {
	service *services.ReportDownloadService
}

func NewReportDownloadHandler(
	service *services.ReportDownloadService,
) *ReportDownloadHandler {
	return &ReportDownloadHandler{
		service: service,
	}
}

// CreateDownloadLink creates a time-limited link for a completed report.
// Admin and Staff access is enforced by the protected route.
func (h *ReportDownloadHandler) CreateDownloadLink(c *gin.Context) {
	reportID, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Invalid report ID",
		})
		return
	}

	token, expiresAt, err := h.service.CreateDownloadToken(
		c.Request.Context(),
		reportID,
	)
	if err != nil {
		switch {
		case errors.Is(err, services.ErrDownloadReportNotFound):
			c.JSON(http.StatusNotFound, gin.H{
				"success": false,
				"message": "Report not found",
			})
		case errors.Is(err, services.ErrReportNotCompleted):
			c.JSON(http.StatusConflict, gin.H{
				"success": false,
				"message": "Only completed reports can be downloaded",
			})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{
				"success": false,
				"message": "Could not create report download link",
			})
		}
		return
	}

	c.JSON(http.StatusCreated, gin.H{
		"success": true,
		"message": "Report download link created successfully",
		"data": gin.H{
			"downloadPath": "/api/report-downloads/" + token,
			"expiresAt":    expiresAt.Format(time.RFC3339),
		},
	})
}

// DownloadReportPDF validates the token and returns the report PDF.
func (h *ReportDownloadHandler) DownloadReportPDF(c *gin.Context) {
	token := c.Param("token")

	report, err := h.service.GetReportByToken(
		c.Request.Context(),
		token,
	)
	if err != nil {
		switch {
		case errors.Is(err, services.ErrInvalidDownloadToken):
			c.JSON(http.StatusUnauthorized, gin.H{
				"success": false,
				"message": "Invalid or expired download link",
			})
		case errors.Is(err, services.ErrDownloadReportNotFound):
			c.JSON(http.StatusNotFound, gin.H{
				"success": false,
				"message": "Report not found",
			})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{
				"success": false,
				"message": "Could not retrieve report",
			})
		}
		return
	}

	pdfBytes, err := services.GenerateReportPDF(report)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Could not generate report PDF",
		})
		return
	}

	filename := "laboratory-report-" + report.ID.Hex() + ".pdf"

	c.Header("Content-Disposition", `attachment; filename="`+filename+`"`)
	c.Header("Cache-Control", "no-store")
	c.Data(http.StatusOK, "application/pdf", pdfBytes)
}
