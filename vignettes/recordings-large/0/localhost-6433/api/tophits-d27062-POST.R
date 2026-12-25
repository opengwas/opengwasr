structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:57 GMT", 
        server = "uvicorn", location = "/api/jobs/b34da20c", 
        `retry-after` = "5", `x-ogdb-cost-estimate` = "4", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "94531ac6-b15f-4107-9a9a-9839f3e64cb4"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"b34da20c\",\"status_url\":\"/api/jobs/b34da20c\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:9e625dc4ec4d436582b7ea7115d432adf98ab6aaa8a8902515717cb11cb76b08\",\"query_hash\":\"sha256:9e625dc4ec4d436582b7ea7115d432adf98ab6aaa8a8902515717cb11cb76b08\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000128, 
    starttransfer = 0.024025, total = 0.024129), cache = new.env(parent = emptyenv())), class = "httr2_response")
