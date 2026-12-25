structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:08 GMT", 
        server = "uvicorn", location = "/api/jobs/3c353589", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "5", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "300c11d1-023b-4ef3-a114-4ec219a39f43"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"3c353589\",\"status_url\":\"/api/jobs/3c353589\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:5e8a9c4d677dc6a2af45aae3f5f5e84a92213dbe499802b7b364912b211f0f66\",\"query_hash\":\"sha256:5e8a9c4d677dc6a2af45aae3f5f5e84a92213dbe499802b7b364912b211f0f66\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.1e-05, 
    starttransfer = 0.011626, total = 0.011869), cache = new.env(parent = emptyenv())), class = "httr2_response")
