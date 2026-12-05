package handlers

import (
	"errors"
	"net/http"
	"strings"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/services"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/v2/bson"
)

type TestHandler struct {
	testService *services.TestService
}

func NewTestHandler(testService *services.TestService) *TestHandler {
	return &TestHandler{testService: testService}
}

type TestRequest struct {
	Code       string                 `json:"code"`
	Name       string                 `json:"name"`
	Category   string                 `json:"category"`
	Price      float64                `json:"price"`
	Parameters []models.TestParameter `json:"parameters"`
}

func (r TestRequest) model() *models.Test {
	return &models.Test{
		Code:       strings.ToUpper(strings.TrimSpace(r.Code)),
		Name:       strings.TrimSpace(r.Name),
		Category:   strings.TrimSpace(r.Category),
		Price:      r.Price,
		Parameters: r.Parameters,
	}
}

func (h *TestHandler) CreateTest(c *gin.Context) {
	var request TestRequest
	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid request body"})
		return
	}
	if err := h.testService.CreateTest(c.Request.Context(), request.model()); err != nil {
		writeTestServiceError(c, err, "create")
		return
	}
	c.JSON(http.StatusCreated, gin.H{"status": "success", "message": "Laboratory test created successfully"})
}

func (h *TestHandler) UpdateTest(c *gin.Context) {
	id, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid test ID"})
		return
	}
	var request TestRequest
	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid request body"})
		return
	}
	if err := h.testService.UpdateTest(c.Request.Context(), id, request.model()); err != nil {
		writeTestServiceError(c, err, "update")
		return
	}
	c.JSON(http.StatusOK, gin.H{"status": "success", "message": "Laboratory test updated successfully"})
}

func (h *TestHandler) DeleteTest(c *gin.Context) {
	id, err := bson.ObjectIDFromHex(c.Param("id"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid test ID"})
		return
	}
	if err := h.testService.DeleteTest(c.Request.Context(), id); err != nil {
		writeTestServiceError(c, err, "delete")
		return
	}
	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "Laboratory test removed from the active catalogue",
	})
}

func writeTestServiceError(c *gin.Context, err error, operation string) {
	switch {
	case errors.Is(err, services.ErrInvalidTest):
		c.JSON(http.StatusBadRequest, gin.H{"status": "error", "message": "Invalid test details"})
	case errors.Is(err, services.ErrTestCodeExists):
		c.JSON(http.StatusConflict, gin.H{"status": "error", "message": "Test code already exists"})
	case errors.Is(err, services.ErrCatalogTestNotFound):
		c.JSON(http.StatusNotFound, gin.H{"status": "error", "message": "Laboratory test not found"})
	default:
		c.JSON(http.StatusInternalServerError, gin.H{
			"status":  "error",
			"message": "Failed to " + operation + " laboratory test",
		})
	}
}

func (h *TestHandler) GetTests(c *gin.Context) {
	tests, err := h.testService.GetTests(c.Request.Context())
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"status": "error", "message": "Failed to retrieve laboratory tests"})
		return
	}
	c.JSON(http.StatusOK, gin.H{
		"status":  "success",
		"message": "Laboratory tests retrieved successfully",
		"data":    tests,
	})
}
