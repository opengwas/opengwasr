structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:12 GMT", 
        server = "uvicorn", location = "/api/jobs/d345e612", 
        `retry-after` = "3", `x-ogdb-cost-estimate` = "3", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "4184901f-f8d1-46bf-9277-6d0a9f20cb2b"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"d345e612\",\"status_url\":\"/api/jobs/d345e612\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:4b438a77ccaeea65407293733e228107a7e986d9d58b535bf9edd8a4cee3574b\",\"query_hash\":\"sha256:4b438a77ccaeea65407293733e228107a7e986d9d58b535bf9edd8a4cee3574b\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 9.2e-05, 
    starttransfer = 0.012103, total = 0.012346), cache = new.env(parent = emptyenv())), class = "httr2_response")
