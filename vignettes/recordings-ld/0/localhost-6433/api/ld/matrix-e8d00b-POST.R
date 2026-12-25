structure(list(method = "POST", url = "http://localhost:6433/api/ld/matrix", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:18 GMT", 
        server = "uvicorn", location = "/api/jobs/723d136a", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "519ecbb2-78f4-43a2-b092-b323ab3c3f3b"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"723d136a\",\"status_url\":\"/api/jobs/723d136a\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:2e5ee5d1af50164e535ab7bd50430a4da2cfd5101bfcbe2c839e2bc20423cf41\",\"query_hash\":\"sha256:2e5ee5d1af50164e535ab7bd50430a4da2cfd5101bfcbe2c839e2bc20423cf41\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000137, 
    starttransfer = 0.027181, total = 0.027261), cache = new.env(parent = emptyenv())), class = "httr2_response")
