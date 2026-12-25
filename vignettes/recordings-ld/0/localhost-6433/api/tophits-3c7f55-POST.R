structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:10 GMT", 
        server = "uvicorn", location = "/api/jobs/26ff0e9d", 
        `retry-after` = "6", `x-ogdb-cost-estimate` = "4", `content-length` = "394", 
        `content-type` = "application/json", `x-request-id` = "d017ff1f-f81e-4c8e-aa11-27431407ba43"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"26ff0e9d\",\"status_url\":\"/api/jobs/26ff0e9d\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:53cda0b575380e5f31566e88b5cdb499a3602d5578ce6c15c891fc5100ac210b\",\"query_hash\":\"sha256:53cda0b575380e5f31566e88b5cdb499a3602d5578ce6c15c891fc5100ac210b\",\"existing\":false,\"queue_position\":1,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000143, 
    starttransfer = 0.027913, total = 0.028025), cache = new.env(parent = emptyenv())), class = "httr2_response")
