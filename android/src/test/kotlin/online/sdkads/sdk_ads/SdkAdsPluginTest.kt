package online.sdkads.sdk_ads

import kotlin.test.Test
import kotlin.test.assertEquals
import online.sdkads.SDKAdsShowResult

class SdkAdsPluginTest {
    @Test fun noFill() {
        assertEquals(mapOf("outcome" to "noFill"), encodeResult(SDKAdsShowResult.NoFill))
    }

    @Test fun networkHandoff() {
        val result = encodeResult(SDKAdsShowResult.Network("rewarded"))
        assertEquals("network", result["outcome"])
        assertEquals("rewarded", result["placement"])
        assertEquals(null, result["rewarded"])
    }

    @Test fun completion() {
        val result = encodeResult(SDKAdsShowResult.Finished(true, "delivery"))
        assertEquals("finished", result["outcome"])
        assertEquals(true, result["rewarded"])
        assertEquals("delivery", result["deliveryId"])
    }
}
