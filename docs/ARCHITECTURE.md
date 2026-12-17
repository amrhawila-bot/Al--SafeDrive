# Architecture
Mobile app -> camera pipeline + platform health adapters
-> normalized sensor event schema -> local inference
-> vehicle-aware explainable risk engine -> local alerts + trip/event log
-> optional backend/dashboard (explicit consent only).
Offline core alerts must keep working.
Data flow: raw video stays on device by default; only derived events
(timestamp, type, confidence, quality, evidence) are stored locally.
