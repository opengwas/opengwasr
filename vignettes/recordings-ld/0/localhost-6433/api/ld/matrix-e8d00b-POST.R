structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:03 GMT", 
        server = "uvicorn", location = "/api/jobs/dbecaa0f", 
        `retry-after` = "3", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "230b5fc5-913d-438b-8531-c3db8b246156"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"dbecaa0f\",\"status_url\":\"/api/jobs/dbecaa0f\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:2e5ee5d1af50164e535ab7bd50430a4da2cfd5101bfcbe2c839e2bc20423cf41\",\"query_hash\":\"sha256:2e5ee5d1af50164e535ab7bd50430a4da2cfd5101bfcbe2c839e2bc20423cf41\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 6.8e-05, 
    starttransfer = 0.010646, total = 0.010737), cache = new.env(parent = emptyenv())), class = "httr2_response")
