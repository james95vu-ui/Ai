// No sender, account ID, balances or amounts go to Firebase.
/** @typedef {{notice_id:string,binding:string,token:string}} PushRow */
/** @param {PushRow} row */
export function fcmMessage(row) {
  return { message: {
    token: row.token,
    data: { kind: "transfer_received", receipt: row.notice_id, binding: row.binding },
    android: { priority: "HIGH", ttl: "3600s" },
  } };
}

/**
 * @param {PushRow[]} rows
 * @param {(row:PushRow) => Promise<{ok:boolean,body:any}>} send
 * @param {(row:PushRow,result:string) => Promise<void>} finish
 */
export async function dispatch(rows, send, finish) {
  const totals = { sent: 0, unregistered: 0, retry: 0, finish_failed: 0 };
  // Bound in-flight calls; a crashed run leaves a lease that expires in two minutes.
  for (let i = 0; i < rows.length; i += 4) {
    await Promise.all(rows.slice(i, i + 4).map(async (row) => {
      let result = "retry";
      try {
        const response = await send(row);
        if (response.ok) result = "sent";
        else if (response.body?.error?.details?.some?.(detail => detail?.["@type"] ===
          "type.googleapis.com/google.firebase.fcm.v1.FcmError" && detail.errorCode === "UNREGISTERED")) result = "unregistered";
      } catch {
        // Transport errors are transient; the queue will try again.
      }
      try {
        await finish(row, result);
        totals[result]++;
      } catch {
        totals.finish_failed++;
      }
    }));
  }
  return totals;
}
