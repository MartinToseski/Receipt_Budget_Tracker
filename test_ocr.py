
from PIL import Image
import pytesseract

# Change this to the path of a real receipt image.
IMAGE_PATH = "test_receipt.jpg"

image = Image.open(IMAGE_PATH)

text = pytesseract.image_to_string(
    image,
    lang="lit+eng",
    config="--psm 6",
)

print("========== OCR RESULT ==========")
print(text)
