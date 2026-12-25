structure(list(method = "POST", url = "http://localhost:6433/api/variants/rsid", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:57:17 GMT", 
        server = "uvicorn", location = "/api/jobs/d0d230f8", 
        `retry-after` = "1", `x-ogdb-cost-estimate` = "1", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "5c31cf4e-03b7-4567-bf2d-f4a54214ec7c"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"d0d230f8\",\"status_url\":\"/api/jobs/d0d230f8\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:9d16b780220ddbb3dd80e28d29d32e27d997a67d11cda01267ec56348e226e43\",\"query_hash\":\"sha256:9d16b780220ddbb3dd80e28d29d32e27d997a67d11cda01267ec56348e226e43\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 7.9e-05, 
    starttransfer = 0.010204, total = 0.010367), cache = new.env(parent = emptyenv())), class = "httr2_response")
