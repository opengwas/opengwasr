structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:45:37 GMT", 
        server = "uvicorn", location = "/api/jobs/28033739", 
        `retry-after` = "2", `x-ogdb-cost-estimate` = "2", `content-length` = "397", 
        `content-type` = "application/json", `x-request-id` = "a5eceef8-ae41-4dd1-80e5-6b713ce16022"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"28033739\",\"status_url\":\"/api/jobs/28033739\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:0a7f793e599b865d8566229ce7e49ce2259ae17d00d5a83c6c71d5e0ad996068\",\"query_hash\":\"sha256:0a7f793e599b865d8566229ce7e49ce2259ae17d00d5a83c6c71d5e0ad996068\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 0.000123, 
    starttransfer = 0.021704, total = 0.02181), cache = new.env(parent = emptyenv())), class = "httr2_response")
