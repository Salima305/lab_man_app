package services

import (
	"testing"

	"lab-man-app/backend/internal/models"
)

func TestNormalizeAndValidateTest(t *testing.T) {
	t.Run("normalizes fields and accepts valid ranges", func(t *testing.T) {
		test := &models.Test{
			Code:     " cbc ",
			Name:     " Complete Blood Count ",
			Category: " Hematology ",
			Price:    125.5,
			Parameters: []models.TestParameter{{
				Name:      " Hemoglobin ",
				Unit:      " g/dL ",
				MinNormal: 12,
				MaxNormal: 16,
			}},
		}

		if err := normalizeAndValidateTest(test); err != nil {
			t.Fatalf("normalizeAndValidateTest() error = %v", err)
		}
		if test.Code != "CBC" || test.Name != "Complete Blood Count" ||
			test.Category != "Hematology" || test.Parameters[0].Name != "Hemoglobin" ||
			test.Parameters[0].Unit != "g/dL" {
			t.Fatalf("test was not normalized: %#v", test)
		}
	})

	tests := []struct {
		name string
		item models.Test
	}{
		{
			name: "missing required details",
			item: models.Test{Code: "CBC", Name: "CBC", Category: ""},
		},
		{
			name: "negative price",
			item: models.Test{Code: "CBC", Name: "CBC", Category: "Blood", Price: -1},
		},
		{
			name: "invalid reference range",
			item: models.Test{
				Code: "CBC", Name: "CBC", Category: "Blood",
				Parameters: []models.TestParameter{{
					Name: "Hemoglobin", Unit: "g/dL", MinNormal: 16, MaxNormal: 12,
				}},
			},
		},
	}

	for _, testCase := range tests {
		t.Run(testCase.name, func(t *testing.T) {
			if err := normalizeAndValidateTest(&testCase.item); err != ErrInvalidTest {
				t.Fatalf("normalizeAndValidateTest() error = %v, want %v", err, ErrInvalidTest)
			}
		})
	}
}
