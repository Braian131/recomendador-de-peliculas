package config

import (
	"net/http"
	"sync"
	"time"
)

var (
	HTTPPool *http.Client
	poolOnce sync.Once
)

func InitHTTPClients() {
	poolOnce.Do(func() {
		HTTPPool = &http.Client{
			Transport: &http.Transport{
				MaxIdleConns:        100,
				MaxIdleConnsPerHost: 10,
				IdleConnTimeout:     90 * time.Second,
				DisableKeepAlives:   false,
			},
			Timeout: 30 * time.Second,
		}
	})
}

func GetHTTPClient() *http.Client {
	if HTTPPool == nil {
		InitHTTPClients()
	}
	return HTTPPool
}
