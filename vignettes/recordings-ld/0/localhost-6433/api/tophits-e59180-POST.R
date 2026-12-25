structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:59:05 GMT", 
        server = "uvicorn", location = "/api/jobs/dd6a5f59", 
        `retry-after` = "13", `x-ogdb-cost-estimate` = "3", `content-length` = "398", 
        `content-type` = "application/json", `x-request-id` = "00f4743b-cf40-4d0c-b8ad-28a9ac50b62c"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"dd6a5f59\",\"status_url\":\"/api/jobs/dd6a5f59\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:495782d64d4c23f8a58b39dc4cee83b17834d4ca1cfb617871d62a98afe7a124\",\"query_hash\":\"sha256:495782d64d4c23f8a58b39dc4cee83b17834d4ca1cfb617871d62a98afe7a124\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.3e-05, 
    starttransfer = 0.010596, total = 0.010678), cache = new.env(parent = emptyenv())), class = "httr2_response")
