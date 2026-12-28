package models

type PubSubMessage struct {
	JobID   string `json:"job_id"`
	MovieID uint   `json:"movie_id,omitempty"`
	Status  string `json:"status,omitempty"`
	Error   string `json:"error,omitempty"`
}

