structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:38 GMT", 
        server = "uvicorn", location = "/api/jobs/9cb067b0", 
        `retry-after` = "10", `x-ogdb-cost-estimate` = "5", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "7358fe7c-8b81-4aea-b3b3-b6f34b10e027"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"9cb067b0\",\"status_url\":\"/api/jobs/9cb067b0\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:778bc89c98c0d109d543fb3ad93137e9e06cac7ab6533710ffc3d08b325c0e3d\",\"query_hash\":\"sha256:778bc89c98c0d109d543fb3ad93137e9e06cac7ab6533710ffc3d08b325c0e3d\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000168, 
    starttransfer = 0.033048, total = 0.033156), cache = new.env(parent = emptyenv())), class = "httr2_response")
