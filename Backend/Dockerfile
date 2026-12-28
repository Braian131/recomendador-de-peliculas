FROM golang:1.27.5-alpine AS builder
WORKDIR /app

# Copy go modules and download dependencies
COPY go.mod go.sum ./
RUN go mod download

# Copy the entire project source code
COPY cmd/ ./cmd/
COPY internal/ ./internal/

# Build the API binary pointing to cmd/api/main.go
RUN go build -o main ./cmd/api/main.go

FROM alpine:3.24
WORKDIR /root/

# Copy only the built binary from builder stage
COPY --from=builder /app/main .

EXPOSE 8080
CMD ["./main"]