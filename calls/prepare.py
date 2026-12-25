"""Makes calls/people.csv from the original spreadsheet (UCI, "Default of Credit Card Clients", CC BY 4.0).

pip install pandas xlrd
python calls/prepare.py "default of credit card clients.xls"

Keeps only people who were behind on their card in September 2005 and owed something: how many months
behind, what they owed, and whether they missed October's payment.
"""

import sys
from pathlib import Path

import pandas as pd

TO_DOLLARS = 33  # Taiwan dollars to one US dollar, roughly, that autumn
d = pd.read_excel(sys.argv[1], header=1)
out = pd.DataFrame({
    "months": d.PAY_0,
    "owed": (d.BILL_AMT1 / TO_DOLLARS).round().astype(int),
    "missed": d["default payment next month"],
})
out = out[(out.months >= 1) & (out.owed > 0)]
out.to_csv(Path(__file__).with_name("people.csv"), index=False, lineterminator="\n")
print(len(d), "people,", len(out), "behind,", int(out.missed.sum()), "missed the next payment")
