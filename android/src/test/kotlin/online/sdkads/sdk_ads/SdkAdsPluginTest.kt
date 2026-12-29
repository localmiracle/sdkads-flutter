package online.sdkads.sdk_ads

import kotlin.test.Test
import kotlin.test.assertEquals
import online.sdkads.SDKAdsReward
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

    @Test fun interactiveReward() {
        val sent = mutableListOf<Map<String, Any?>>()
        val events = InteractiveEvents { sent += it }
        events.onUserEarnedReward("bonus", SDKAdsReward("rw_1", "coins", 50))
        events.onAdClosed("bonus", "completed")
        assertEquals(
            listOf<Map<String, Any?>>(
                mapOf("event" to "reward", "placement" to "bonus", "id" to "rw_1", "type" to "coins", "amount" to 50, "test" to false),
                mapOf("event" to "closed", "placement" to "bonus", "reason" to "completed"),
            ),
            sent,
        )
    }

    @Test fun completion() {
        val result = encodeResult(SDKAdsShowResult.Finished(true, "delivery"))
        assertEquals("finished", result["outcome"])
        assertEquals(true, result["rewarded"])
        assertEquals("delivery", result["deliveryId"])
    }
}
