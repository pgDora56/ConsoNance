package main

import "fmt"

const (
	// Version is the current version of ConsoNance
	Version = "26.03.0"
	
	// AppName is the application name
	AppName = "ConsoNance"
)

// GetVersionString returns a formatted version string
func GetVersionString() string {
	return fmt.Sprintf("%s v%s", AppName, Version)
}

