package downloader

import (
	"github.com/go-chi/chi/v5"
)

type Handler struct {
	manager *Manager
}

func NewHandler(manager *Manager) *Handler {
	return &Handler{
		manager: manager,
	}
}

func (h *Handler) Mount(r chi.Router) {
	r.Route("/jobs", func(r chi.Router) {
		r.Delete("/{id}", h.CancelJob)
		r.Post("/{id}/retry", h.RetryJob)
	})
}
