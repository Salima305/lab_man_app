package handlers

import (
	"errors"
	"net/http"
	"strconv"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/services"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
)

type ReportHandler struct {
	reportService *services.ReportService
}

func NewReportHandler(reportService *services.ReportService) *ReportHandler {
	return &ReportHandler{
		reportService: reportService,
	}
}

type updateReportRequest struct {
	Parameters []services.ReportParameterInput `json:"parameters"`
	Remarks    string                          `json:"remarks"`
	Status     models.ReportStatus             `json:"status"`
}

func (h *ReportHandler) InitializeReports(c *gin.Context) {
	billID, err := bson.ObjectIDFromHex(c.Param("billId"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "message": "Invalid bill ID"})
		return
	}

	reports, err := h.reportService.InitializeReportsForBill(c.Request.Context(), billID)
	if err != nil {
		switch {
		case errors.Is(err, services.ErrBillNotFound):
			c.JSON(http.StatusNotFound, gin.H{"success": false, "message": "Bill not found"})
		case errors.Is(err, services.ErrReportExists):
			c.JSON(http.StatusConflict, gin.H{"success": false, "message": "Reports already initialized"})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"success": false, "message": "Could not initialize reports"})
		}
		return
	}

	c.JSON(http.StatusCreated, gin.H{
		"success": true,
		"message": "Reports initialized successfully",
		"data":    reports,
	})
}

func (h *ReportHandler) UpdateReport(c *gin.Context) {
	reportID, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "message": "Invalid report ID"})
		return
	}

	var request updateReportRequest
	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"success": false, "message": "Invalid request body"})
		return
	}

	report, err := h.reportService.UpdateReport(
		c.Request.Context(),
		reportID,
		services.UpdateReportInput{
			Parameters: request.Parameters,
			Remarks:    request.Remarks,
			Status:     request.Status,
		},
	)
	if err != nil {
		switch {
		case errors.Is(err, services.ErrReportNotFound), errors.Is(err, mongo.ErrNoDocuments):
			c.JSON(http.StatusNotFound, gin.H{"success": false, "message": "Report not found"})
		case errors.Is(err, services.ErrInvalidReport):
			c.JSON(http.StatusBadRequest, gin.H{"success": false, "message": err.Error()})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{"success": false, "message": "Could not update report"})
		}
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"message": "Report updated successfully",
		"data":    report,
	})
}

func (h *ReportHandler) GetReports(c *gin.Context) {
	page, err := strconv.ParseInt(c.DefaultQuery("page", "1"), 10, 64)
	if err != nil || page < 1 {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Page must be a positive number",
		})
		return
	}

	limit, err := strconv.ParseInt(c.DefaultQuery("limit", "10"), 10, 64)
	if err != nil || limit < 1 || limit > 100 {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Limit must be between 1 and 100",
		})
		return
	}

	search := c.Query("search")
	status := c.Query("status")

	switch status {
	case "", string(models.ReportPending),
		string(models.ReportDraft),
		string(models.ReportCompleted):
		// Valid status.
	default:
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Invalid report status",
		})
		return
	}

	reports, total, err := h.reportService.GetReports(
		c.Request.Context(),
		page,
		limit,
		search,
		status,
	)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Could not retrieve reports",
		})
		return
	}

	totalPages := int64(0)
	if total > 0 {
		totalPages = (total + limit - 1) / limit
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    reports,
		"pagination": gin.H{
			"page":       page,
			"limit":      limit,
			"total":      total,
			"totalPages": totalPages,
		},
	})
}

func (h *ReportHandler) GetReport(c *gin.Context) {
	reportID, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Invalid report ID",
		})
		return
	}

	report, err := h.reportService.GetReport(
		c.Request.Context(),
		reportID,
	)
	if err != nil {
		if errors.Is(err, mongo.ErrNoDocuments) {
			c.JSON(http.StatusNotFound, gin.H{
				"success": false,
				"message": "Report not found",
			})
			return
		}

		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Could not retrieve report",
		})
		return
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    report,
	})
}
