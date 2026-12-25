structure(list(method = "POST", url = "http://localhost:6433/api/ld/clump", 
    status_code = 422L, headers = structure(list(date = "Fri, 25 Dec 2026 10:59:04 GMT", 
        server = "uvicorn", `content-length` = "598", `content-type` = "application/json", 
        `x-request-id` = "98c828de-90c0-4b0b-967e-517012f5ff18"), class = "httr2_headers"), 
    body = charToRaw("{\"error\":\"ld_refusal\",\"reason\":\"window_over_far\",\"message\":\"a 10,000,000 bp window reaches past 8,032,456 bp, where pairs are Not Measured\",\"store\":\"panukb-EUR-X-k15-cpra\",\"ld_id\":\"OGL-00006\",\"kind\":\"ld_store\",\"ancestry\":\"EUR\",\"t_far\":0.001,\"t_partner\":0.001,\"near_bp\":3000000,\"far_bp\":8032456,\"detail\":{\"error\":\"ld_refusal\",\"reason\":\"window_over_far\",\"message\":\"a 10,000,000 bp window reaches past 8,032,456 bp, where pairs are Not Measured\",\"store\":\"panukb-EUR-X-k15-cpra\",\"ld_id\":\"OGL-00006\",\"kind\":\"ld_store\",\"ancestry\":\"EUR\",\"t_far\":0.001,\"t_partner\":0.001,\"near_bp\":3000000,\"far_bp\":8032456}}"), 
    timing = c(redirect = 0, namelookup = 0, connect = 0, pretransfer = 8.4e-05, 
    starttransfer = 0.005717, total = 0.005738), cache = new.env(parent = emptyenv())), class = "httr2_response")
