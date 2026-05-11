module github.com/pgDora56/ConsoNance

go 1.25.1

require (
	github.com/disgoorg/disgo v0.19.2
	github.com/disgoorg/godave/golibdave v0.1.0
	github.com/disgoorg/snowflake/v2 v2.0.3
	github.com/gen2brain/malgo v0.11.24
	gopkg.in/yaml.v3 v3.0.1
	layeh.com/gopus v0.0.0-20210501142526-1ee02d434e32
)

require (
	github.com/disgoorg/godave v0.1.0 // indirect
	github.com/disgoorg/godave/libdave v0.1.0 // indirect
	github.com/disgoorg/json/v2 v2.0.0 // indirect
	github.com/disgoorg/omit v1.0.0 // indirect
	github.com/gorilla/websocket v1.5.3 // indirect
	github.com/klauspost/compress v1.18.4 // indirect
	github.com/sasha-s/go-csync v0.0.0-20240107134140-fcbab37b09ad // indirect
	golang.org/x/crypto v0.48.0 // indirect
	golang.org/x/sys v0.41.0 // indirect
)

// PR#5 patch: fix nil key ratchet race condition during DAVE epoch transitions
// https://github.com/disgoorg/godave/pull/5
replace (
	github.com/disgoorg/godave/golibdave v0.1.0 => ./vendor_patch/golibdave
	github.com/disgoorg/godave/libdave v0.1.0 => ./vendor_patch/libdave
)
