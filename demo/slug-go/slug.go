package slug

import (
	"regexp"
	"strings"
)

var nonSlug = regexp.MustCompile(`[^a-z0-9]+`)

func Slugify(text string) string {
	text = strings.ToLower(strings.TrimSpace(text))
	text = nonSlug.ReplaceAllString(text, "-")
	return strings.Trim(text, "-")
}
