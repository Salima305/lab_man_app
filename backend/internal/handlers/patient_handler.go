package handlers

import (
	"errors"
	"net/http"
	"strconv"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/services"

	"github.com/gin-gonic/gin"
)

type PatientHandler struct {
	service *services.PatientService
}

func NewPatientHandler(service *services.PatientService) *PatientHandler {
	return &PatientHandler{service: service}
}

type CreatePatientRequest struct {
	Name   string `json:"name"`
	Age    int    `json:"age"`
	Gender string `json:"gender"`
	Phone  string `json:"phone"`
}

func (h *PatientHandler) CreatePatient(c *gin.Context) {
	var request CreatePatientRequest

	if err := c.ShouldBindJSON(&request); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Invalid request body",
		})
		return
	}

	patient, err := h.service.CreatePatient(
		c.Request.Context(),
		services.CreatePatientInput{
			Name:   request.Name,
			Age:    request.Age,
			Gender: models.PatientGender(request.Gender),
			Phone:  request.Phone,
		},
	)

	if err != nil {
		if errors.Is(err, services.ErrInvalidPatient) {
			c.JSON(http.StatusBadRequest, gin.H{
				"success": false,
				"message": "Invalid patient details",
			})
			return
		}

		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Failed to create patient",
		})
		return
	}

	c.JSON(http.StatusCreated, gin.H{
		"success": true,
		"message": "Patient created successfully",
		"data":    patient,
	})
}

func (h *PatientHandler) SearchPatients(c *gin.Context) {
	phone := c.Query("phone")

	page, err := strconv.ParseInt(c.DefaultQuery("page", "1"), 10, 64)
	if err != nil || page < 1 {
		c.JSON(http.StatusBadRequest, gin.H{
			"success": false,
			"message": "Page must be greater than or equal to 1",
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

	patients, total, err := h.service.SearchByPhonePaginated(
		c.Request.Context(),
		phone,
		page,
		limit,
	)

	if err != nil {
		if errors.Is(err, services.ErrInvalidPatient) {
			c.JSON(http.StatusBadRequest, gin.H{
				"success": false,
				"message": "Phone number is required",
			})
			return
		}

		c.JSON(http.StatusInternalServerError, gin.H{
			"success": false,
			"message": "Failed to search patients",
		})
		return
	}

	totalPages := (total + limit - 1) / limit

	c.JSON(http.StatusOK, gin.H{
		"success": true,
		"data":    patients,
		"pagination": gin.H{
			"page":       page,
			"limit":      limit,
			"total":      total,
			"totalPages": totalPages,
		},
	})
}
