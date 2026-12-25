structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:21 GMT", 
        server = "uvicorn", location = "/api/jobs/21e96b3a", 
        `retry-after` = "10", `x-ogdb-cost-estimate` = "12", 
        `content-length` = "397", `content-type` = "application/json", 
        `x-request-id` = "dcf4a9fa-b66b-429d-b5fd-be1f8ec5f72a"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"21e96b3a\",\"status_url\":\"/api/jobs/21e96b3a\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:5e8a9c4d677dc6a2af45aae3f5f5e84a92213dbe499802b7b364912b211f0f66\",\"query_hash\":\"sha256:5e8a9c4d677dc6a2af45aae3f5f5e84a92213dbe499802b7b364912b211f0f66\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000159, 
    starttransfer = 0.031369, total = 0.031493), cache = new.env(parent = emptyenv())), class = "httr2_response")
