structure(list(method = "POST", url = "http://localhost:6433/api/tophits", 
    status_code = 202L, headers = structure(list(date = "Fri, 25 Dec 2026 10:58:12 GMT", 
        server = "uvicorn", location = "/api/jobs/a0922175", 
        `retry-after` = "3", `x-ogdb-cost-estimate` = "2", `content-length` = "396", 
        `content-type` = "application/json", `x-request-id` = "bd539160-65f2-43da-8c96-2fad2768e588"), class = "httr2_headers"), 
    body = charToRaw("{\"job_id\":\"a0922175\",\"status_url\":\"/api/jobs/a0922175\",\"status\":\"queued\",\"request_fingerprint\":\"sha256:0a7f793e599b865d8566229ce7e49ce2259ae17d00d5a83c6c71d5e0ad996068\",\"query_hash\":\"sha256:0a7f793e599b865d8566229ce7e49ce2259ae17d00d5a83c6c71d5e0ad996068\",\"existing\":false,\"queue_position\":null,\"poll_after_seconds\":0,\"ignored_fields\":[]}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.6e-05, 
    starttransfer = 0.010897, total = 0.011146), cache = new.env(parent = emptyenv())), class = "httr2_response")
