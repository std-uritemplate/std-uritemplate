package stduritemplate

import (
	"math"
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

func TestExpandFloat32(t *testing.T) {
	result, err := Expand("{f,g,z}", Substitutions{"f": float32(0.1), "g": float32(1), "z": float32(math.Copysign(0, -1))})
	assert.Nil(t, err)
	assert.Equal(t, "0.1,1,0", result)
}
