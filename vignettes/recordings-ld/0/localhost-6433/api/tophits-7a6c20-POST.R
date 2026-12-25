structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:46:10 GMT", 
        server = "uvicorn", location = "/api/jobs/4dff5cba", 
        `retry-after` = "7", `x-ogdb-cost-estimate` = "4", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "06b2404b-348a-4e81-8316-5e9e4bb8eb7e"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"4dff5cba\",\"status_url\":\"/api/jobs/4dff5cba\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:8e3211b48f609a8d0907445173fba82954a52a0b4d508b0f34f4bddd4661e810\",\"query_hash\":\"sha256:8e3211b48f609a8d0907445173fba82954a52a0b4d508b0f34f4bddd4661e810\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000188, 
    starttransfer = 0.024741, total = 0.024837), cache = new.env(parent = emptyenv())), class = "httr2_response")
