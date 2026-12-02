package stduritemplate

import (
	"testing"

	"github.com/stretchr/testify/assert"
)

func TestExpandStringArray(t *testing.T) {
	urlTemplate := "{+baseurl}/users{?statuses}"
	data := map[string]interface{}{
		"baseurl":  "https://example.com",
		"statuses": []string{"active", "pending"},
	}
	result, err := Expand(urlTemplate, data)
	assert.Nil(t, err)
	assert.Equal(t, "https://example.com/users?statuses=active,pending", result)
}

func TestExpandUnsupportedType(t *testing.T) {
	type point struct{ X int }
	for _, value := range []any{point{1}, make(chan int), []point{{1}}, map[string]point{"a": {1}}} {
		_, err := Expand("{?v}", Substitutions{"v": value})
		assert.Error(t, err, "%T", value)
	}
}
