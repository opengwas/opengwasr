structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:13 GMT", 
        server = "uvicorn", location = "/api/jobs/a22a9f52", 
        `retry-after` = "4", `x-ogdb-cost-estimate` = "3", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "06e999da-8c8c-41d7-b6d3-b0d9f1591c01"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"a22a9f52\",\"status_url\":\"/api/jobs/a22a9f52\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:9670d0e5d4693d92a44d0e7a67b1df50c60fdf15fe4a9b83ae5c7fdca4e4ec17\",\"query_hash\":\"sha256:9670d0e5d4693d92a44d0e7a67b1df50c60fdf15fe4a9b83ae5c7fdca4e4ec17\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.00012, 
    starttransfer = 0.029763, total = 0.029862), cache = new.env(parent = emptyenv())), class = "httr2_response")
