package services

import (
	"context"
	"time"

	"lab-man-app/backend/internal/models"
	"lab-man-app/backend/internal/repositories"
)

// DashboardService contains the business logic for the Admin Dashboard.
type DashboardService struct {
	dashboardRepository *repositories.DashboardRepository
}

// NewDashboardService creates a DashboardService.
func NewDashboardService(
	dashboardRepository *repositories.DashboardRepository,
) *DashboardService {
	return &DashboardService{
		dashboardRepository: dashboardRepository,
	}
}

// GetDashboard retrieves the dashboard summary for the selected period.
func (s *DashboardService) GetDashboard(
	ctx context.Context,
	startDate time.Time,
	endDate time.Time,
) (*models.DashboardSummary, error) {
	return s.dashboardRepository.GetSummary(
		ctx,
		startDate,
		endDate,
	)
}
