package middleware

import (
	"net/url"
	"strings"

	"github.com/gin-gonic/gin"
)

// CORSMiddleware allows requests only from configured frontend origins. Each
// argument may contain one origin or a comma-separated list of origins.
func CORSMiddleware(frontendURLs ...string) gin.HandlerFunc {
	allowedOrigins := make(map[string]struct{})
	for _, configuredURLs := range frontendURLs {
		for _, configuredURL := range strings.Split(configuredURLs, ",") {
			origin := frontendOrigin(configuredURL)
			if origin != "" {
				allowedOrigins[origin] = struct{}{}
			}
		}
	}

	return func(c *gin.Context) {
		origin := c.GetHeader("Origin")
		if _, allowed := allowedOrigins[origin]; origin != "" && allowed {
			c.Header("Access-Control-Allow-Origin", origin)
			c.Header("Vary", "Origin")
			c.Header("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
			c.Header("Access-Control-Allow-Headers", "Origin, Content-Type, Accept, Authorization")
			c.Header("Access-Control-Max-Age", "600")
		}

		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(204)
			return
		}
		c.Next()
	}
}

func frontendOrigin(frontendURL string) string {
	parsed, err := url.Parse(strings.TrimSpace(frontendURL))
	if err != nil || parsed.Scheme == "" || parsed.Host == "" {
		return ""
	}
	return parsed.Scheme + "://" + parsed.Host
}
