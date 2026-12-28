package com.kingzcheung.xime.clipboard.sync

import org.junit.Assert.*
import org.junit.Test

class MacLanProofTest {
    private val code = "ZIME-test-code-123456"
    private val nonce = "ab".repeat(32)
    private val origin = "http://192.168.42.9:18740"
    private val proof = "6n4uE9EklkuYBC+zgkCiCDHo2yJOqFLnzULsKn8DiLw="

    @Test fun acceptsExistingPairingCodeWithoutNewDeviceId() {
        assertTrue(MacLanProof.valid(origin, code, nonce, proof))
        assertTrue(MacLanProof.nonce().matches(Regex("[0-9a-f]{64}")))
    }

    @Test fun refusesStaleNonceOtherMacAndRelayedProof() {
        assertFalse(MacLanProof.valid(origin, code, MacLanProof.nonce(), proof))
        assertFalse(MacLanProof.valid(origin, code + "x", nonce, proof))
        assertFalse(MacLanProof.valid("http://192.168.42.8:18740", code, nonce, proof))
        assertFalse(MacLanProof.valid("http://192.168.42.9:18741", code, nonce, proof))
        assertFalse(MacLanProof.valid(origin, code, nonce, null))
        assertFalse(MacLanProof.valid(origin, code, nonce, "!".repeat(44)))
    }

    @Test fun onlyAcceptsLocalLiteralOrigins() {
        for (host in listOf("127.0.0.1", "0.0.0.0", "8.8.8.8", "mac.local", "10.0.0.1@10.0.0.2", "192.168.1.256")) {
            assertFalse(host, MacLanProof.localOrigin("http://$host:18740"))
        }
        assertFalse(MacLanProof.localOrigin("$origin/path"))
        assertFalse(MacLanProof.localOrigin("http://10.0.0.1:65536"))
        assertTrue(MacLanProof.localOrigin("http://10.0.0.1:18740"))
    }
}
