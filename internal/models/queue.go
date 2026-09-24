package models

import (
	"sync/atomic"
	"time"
)

type PubSubMessage struct {
	JobID   string `json:"job_id"`
	MovieID uint   `json:"movie_id,omitempty"`
	Status  string `json:"status,omitempty"`
	Error   string `json:"error,omitempty"`
}

type WorkerMetrics struct {
	TotalProcessed  int64
	TotalFailed     int64
	TotalGroqErrors int64
	TotalDbErrors   int64
	PanicRecoveries int64
}

var Metrics WorkerMetrics

func (m *WorkerMetrics) IncrementProcessed() {
	atomic.AddInt64(&m.TotalProcessed, 1)
}

func (m *WorkerMetrics) IncrementFailed() {
	atomic.AddInt64(&m.TotalFailed, 1)
}

func (m *WorkerMetrics) IncrementGroqErrors() {
	atomic.AddInt64(&m.TotalGroqErrors, 1)
}

func (m *WorkerMetrics) IncrementDbErrors() {
	atomic.AddInt64(&m.TotalDbErrors, 1)
}

func (m *WorkerMetrics) IncrementPanicRecoveries() {
	atomic.AddInt64(&m.PanicRecoveries, 1)
}

func (m *WorkerMetrics) GetStats() (processed, failed, groqErrors, dbErrors, panics int64) {
	return atomic.LoadInt64(&m.TotalProcessed),
		atomic.LoadInt64(&m.TotalFailed),
		atomic.LoadInt64(&m.TotalGroqErrors),
		atomic.LoadInt64(&m.TotalDbErrors),
		atomic.LoadInt64(&m.PanicRecoveries)
}

const (
	RecoStatusPending   = "pending"
	RecoStatusCompleted = "completed"
	RecoStatusFailed    = "failed"
)

const (
	RecoStatusTTL     = 1 * time.Hour
	RecoLockTTL       = 5 * time.Minute
	WorkerHealthCheck = 60 * time.Second
	WorkerBRPopTimeout = 3 * time.Second
	WorkerMaxRetries  = 3
	WorkerRetryBackoff = 2 * time.Second
)

func RecoStatusKey(jobID string) string {
	return "reco_status:" + jobID
}

func RecoLockKey(userID uint) string {
	return "lock:reco:" + string(rune(userID))
}

func RecoDoneChannel(jobID string) string {
	return "reco_done:" + jobID
}

func RecommendationsQueueKey() string {
	return "recommendations-queue"
}