package handlers

import (
	"errors"
	"net/http"
	"strconv"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/services"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
)

type BillHandler struct {
	service *services.BillService
}

func NewBillHandler(service *services.BillService) *BillHandler {
	return &BillHandler{service: service}
}

type CreateBillRequest struct {
	PatientID   string             `json:"patientId"`
	TestIDs     []string           `json:"testIds"`
	Discount    float64            `json:"discount"`
	PaymentMode models.PaymentMode `json:"paymentMode"`
}

func (h *BillHandler) CreateBill(c *gin.Context) {
	var request CreateBillRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Invalid request body",
		})
		return
	}

	userIDValue, exists := c.Get("userID")
	if !exists {
		c.JSON(http.StatusUnauthorized, gin.H{
			"success": false,
			"message": "Authentication required",
		})
		return
	}

	userID, ok := userIDValue.(string)
	if !ok {
		c.JSON(http.StatusUnauthorized, gin.H{
			"success": false,
			"message": "Invalid authenticated user",
		})
		return
	}

	createdBy, err := bson.ObjectIDFromHex(userID)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{
			"success": false,
			"message": "Invalid authenticated user",
		})
		return
	}

	bill, err := h.service.CreateBill(
		c.Request.Context(),
		services.CreateBillInput{
			PatientID:   request.PatientID,
			TestIDs:     request.TestIDs,
			Discount:    request.Discount,
			PaymentMode: request.PaymentMode,
			CreatedBy:   createdBy,
		},
	)

	if errors.Is(err, services.ErrReportInitialization) {
		c.JSON(http.StatusCreated, gin.H{
			"success":            true,
			"message":            "Bill created, but report initialization is incomplete. Please retry report initialization.",
			"data":               bill,
			"reportsInitialized": false,
		})
		return
	}

	if err != nil {
		switch {
		case errors.Is(err, services.ErrInvalidBill):
			c.JSON(http.StatusBadRequest, gin.H{
				"success": false,
				"message": "Invalid billing details",
			})
		case errors.Is(err, services.ErrPatientNotFound):
			c.JSON(http.StatusNotFound, gin.H{
				"success": false,
				"message": "Patient not found",
			})
		case errors.Is(err, services.ErrTestNotFound):
			c.JSON(http.StatusNotFound, gin.H{
				"success": false,
				"message": "One or more selected tests were not found",
			})
		default:
			c.JSON(http.StatusInternalServerError, gin.H{
				"success": false,
				"message": "Failed to create bill",
			})
		}
		return
	}

	c.JSON(http.StatusCreated, gin.H{
		"success":            true,
		"message":            "Bill created and reports initialized successfully",
		"data":               bill,
		"reportsInitialized": true,
	})
}

func (h *BillHandler) GetBills(c *gin.Context) {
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

	bills, total, err := h.service.GetBills(
		c.Request.Context(),
		page,
		limit,
	)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Failed to retrieve bills",
		})
		return
	}

	totalPages := int64(0)
	if total > 0 {
		totalPages = (total + limit - 1) / limit
	}

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    bills,
		"pagination": gin.H{
			"page":       page,
			"limit":      limit,
			"total":      total,
			"totalPages": totalPages,
		},
	})
}
