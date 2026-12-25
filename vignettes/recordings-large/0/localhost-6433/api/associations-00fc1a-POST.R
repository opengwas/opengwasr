structure(list(method = "POST", url = "http://localhost:6433/api/associations", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:44:48 GMT", 
        server = "uvicorn", location = "/api/jobs/3a409d61", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "1", `content-length` = "394", 
        `content-type` = "application/json", `x-request-id` = "7e65b717-1643-4bee-9222-24b5270b6855"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"3a409d61\",\"status_url\":\"/api/jobs/3a409d61\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:6171357b1aa155285dd54fa33dbbbc3716a05fb008c840b8cf0636d4f43774a2\",\"query_hash\":\"sha256:6171357b1aa155285dd54fa33dbbbc3716a05fb008c840b8cf0636d4f43774a2\",\"existing\":false,\"queue_position\":2,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000129, 
    starttransfer = 0.03032, total = 0.030387), cache = new.env(parent = emptyenv())), class = "httr2_response")
