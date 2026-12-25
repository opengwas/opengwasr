structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:45 GMT", 
        server = "uvicorn", location = "/api/jobs/0421c03c", 
        `retry-after` = "12", `x-ogdb-cost-estimate` = "7", `content-length` = "398", 
        `content-type` = "application/json", `x-request-id` = "d36fb8b2-af70-4132-a713-4526fa84afe3"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"0421c03c\",\"status_url\":\"/api/jobs/0421c03c\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:a8297e306c8348b0abc6a115501cf45aef0da9b602b3e186a48fd9012281f254\",\"query_hash\":\"sha256:a8297e306c8348b0abc6a115501cf45aef0da9b602b3e186a48fd9012281f254\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000168, 
    starttransfer = 0.022818, total = 0.023096), cache = new.env(parent = emptyenv())), class = "httr2_response")
