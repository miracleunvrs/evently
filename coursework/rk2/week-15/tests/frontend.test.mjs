import test from 'node:test';
import assert from 'node:assert/strict';
import {parseAmount, formatAmount} from '../app/src/lib/amount.ts';
import {previewShares, previewWithdraw} from '../app/src/lib/math.ts';
import {describeError} from '../app/src/lib/errors.ts';
test('amounts retain precision beyond Number.MAX_SAFE_INTEGER',()=>{
  const v=parseAmount('9007199254.740993',6); assert.equal(v,9007199254740993n); assert.equal(formatAmount(v,6),'9007199254.740993');
});
test('amount parser accepts comma and rejects malformed/u64 overflow',()=>{
  assert.equal(parseAmount('1,5',6),1500000n);
  for(const v of ['-1','1e3','1.0000001','','18446744073709.551616']) assert.throws(()=>parseAmount(v,6));
});
test('quote matches treasury share rules after profit and insolvency',()=>{
  assert.equal(previewShares(110n,1100n,1000n),100n);
  assert.equal(previewWithdraw(100n,1100n,1000n),110n);
  assert.equal(previewShares(10n,0n,100n),0n);
});
test('funding expiry is explained and confirmation timeout prevents blind retry',()=>{
  assert.match(describeError({error:{errorCode:{code:'FundingClosed'}}}),/Срок/);
  assert.match(describeError({message:'Transaction was not confirmed in 30 seconds'}),/могла пройти/);
});
