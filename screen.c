//								-*- c++ -*-

#include "screen.h"
#include <algorithm>
#include <cstring>

cText2SkinScreen::cText2SkinScreen(bool OffScreen):
	mOsd(OffScreen ? NULL : cOsdProvider::NewOsd(0, 0)),
	mScreen(OffScreen ? new cBitmap(720, 576, 8) : NULL),
	mOffScreen(OffScreen),
	mNumRegions(0),
	mCanvas(NULL),
	mOrigin(0, 0),
	mShownValid(false)
{
}

cText2SkinScreen::~cText2SkinScreen()
{
	for (int i = 0; i < mNumRegions; ++i)
		delete mRegions[i];
	delete mCanvas;
	delete mScreen;
	delete mOsd;
}

eOsdError cText2SkinScreen::SetAreas(const tArea *Areas, int NumAreas)
{
	if (NumAreas < 1 || NumAreas > MAXOSDAREAS)
		return oeTooManyAreas;

	// called again when a display switches its windows (replay message)
	bool again = mNumRegions > 0 || mCanvas != NULL;
	for (int i = 0; i < mNumRegions; ++i)
		delete mRegions[i];
	mNumRegions = 0;
	DELETENULL(mCanvas);
	mOrigin = cPoint(0, 0);
	mShown.clear();
	mShownValid = false;

	// VDR allows SetAreas() again on the same OSD, but not every output device
	// copes with it (softhddevice kept the deleted pixmaps and crashed). New
	// windows get a new OSD, which every output device handles.
	if (again && !mOffScreen) {
		DELETENULL(mOsd);
		mOsd = cOsdProvider::NewOsd(0, 0);
	}

	// A skin asks for true colour with bpp="32" on all windows of a display.
	// VDR handles true colour as a single area, so it covers all windows.
	bool trueColor = !mOffScreen;
	for (int i = 0; i < NumAreas; ++i)
		if (Areas[i].bpp != 32)
			trueColor = false;

	if (trueColor) {
		// The area starts at the top left corner of the OSD. VDR sets the size
		// of a true colour OSD to the size of its area, and output devices like
		// softhddevice clip to that size from the corner: an area further down
		// (channel info, replay, volume) stayed invisible there.
		tArea area = { 0, 0, Areas[0].x2, Areas[0].y2, 32 };
		for (int i = 1; i < NumAreas; ++i) {
			area.x2 = std::max(area.x2, Areas[i].x2);
			area.y2 = std::max(area.y2, Areas[i].y2);
		}
		if (mOsd->CanHandleAreas(&area, 1) == oeOk && mOsd->SetAreas(&area, 1) == oeOk
		    && mOsd->IsTrueColor()) {
			mOrigin = cPoint(area.x1, area.y1);
			mCanvas = new cText2SkinCanvas(cSize(area.Width(), area.Height()));
			Clear();
			return oeOk;
		}
		isyslog("text2skin: true colour OSD not available, using 256 colours");
	}

	// palette mode, windows asking for true colour get 256 colours
	tArea areas[MAXOSDAREAS];
	for (int i = 0; i < NumAreas; ++i) {
		areas[i] = Areas[i];
		if (areas[i].bpp > 8)
			areas[i].bpp = 8;
	}

	if (!mOffScreen) {
		eOsdError result = mOsd->CanHandleAreas(areas, NumAreas);
		if (result == oeOk)
			mOsd->SetAreas(areas, NumAreas);
		else
			return result;
	}

	mNumRegions = NumAreas;
	for (int i = 0; i < mNumRegions; ++i)
		mRegions[i] = new cBitmap(areas[i].Width(), areas[i].Height(), areas[i].bpp, areas[i].x1, areas[i].y1);
	Clear();

	return oeOk;
}

void cText2SkinScreen::Touch(int x1, int y1, int x2, int y2)
{
	for (int i = 0; i < mNumRegions; ++i)
		if (mRegions[i]->Intersects(x1, y1, x2, y2))
			mTouched[i] = true;
}

void cText2SkinScreen::Clear(void)
{
	if (mCanvas) {
		mCanvas->Clear();
		mShownValid = false; // hand over the complete canvas with the next Flush()
		return;
	}
	for (int i = 0; i < mNumRegions; ++i) {
		mTouched[i] = true;
		mRegions[i]->Reset();
		mRegions[i]->Clean();
		mRegions[i]->DrawRectangle(mRegions[i]->X0(), mRegions[i]->Y0(), mRegions[i]->X0() + mRegions[i]->Width() - 1, mRegions[i]->Y0() + mRegions[i]->Height() - 1, clrTransparent);
	}
}

// Alpha blends a block of pixels into the canvas, either from Colors (ARGB)
// or from a palette Bitmap. Pixels of ColorMask are left out.
void cText2SkinScreen::BlendPixels(int x, int y, int Width, int Height, const tColor *Colors,
                                   const cBitmap *Bitmap, const tColor *ColorMask, const tColor *Tint)
{
	x -= mOrigin.X();
	y -= mOrigin.Y();
	cRect r = cRect(x, y, Width, Height).Intersected(mCanvas->DrawPort().Size());
	if (r.IsEmpty())
		return;

	LOCK_PIXMAPS;
	int stride = mCanvas->DrawPort().Width();
	tColor *dst = mCanvas->Pixels();
	for (int iy = r.Top(); iy <= r.Bottom(); ++iy) {
		tColor *d = dst + iy * stride + r.Left();
		for (int ix = r.Left(); ix <= r.Right(); ++ix, ++d) {
			tColor c = Colors ? Colors[(iy - y) * Width + ix - x]
			                  : Bitmap->Color(*Bitmap->Data(ix - x, iy - y));
			if (ColorMask && c == *ColorMask)
				continue;
			if (Tint && (c >> 24)) {
				// the brightness of the pixel scales the tint colour, the alpha of
				// the tint scales the alpha of the pixel: white becomes the tint
				uint l = (((c >> 16) & 0xFF) * 77 + ((c >> 8) & 0xFF) * 150 + (c & 0xFF) * 29) >> 8;
				uint ta = *Tint >> 24;
				c = (((c >> 24) * ta / 255) << 24)
				  | ((((*Tint >> 16) & 0xFF) * l / 255) << 16)
				  | ((((*Tint >> 8) & 0xFF) * l / 255) << 8)
				  | ((*Tint & 0xFF) * l / 255);
			}
			uint8_t a = c >> 24;
			if (a == ALPHA_OPAQUE)
				*d = c;
			else if (a != ALPHA_TRANSPARENT)
				*d = AlphaBlend(c, *d);
		}
	}
	mCanvas->MarkDirty(r);
}

void cText2SkinScreen::DrawBitmap(int x, int y, const cBitmap &Bitmap, const tColor *ColorMask)
{
	if (mCanvas) {
		BlendPixels(x, y, Bitmap.Width(), Bitmap.Height(), NULL, &Bitmap, ColorMask);
		return;
	}
	Touch(x, y, x + Bitmap.Width() - 1, y + Bitmap.Height() - 1);
	for (int i = 0; i < mNumRegions; ++i)
		//DrawBitmapOverlay(*mRegions[i], x, y, (cBitmap&)Bitmap, ColorMask);
		mRegions[i]->DrawBitmap(x, y, Bitmap);
}

void cText2SkinScreen::DrawImage(int x, int y, const cImage &Image, const tColor *ColorMask,
                                 const tColor *Tint)
{
	if (mCanvas)
		BlendPixels(x, y, Image.Width(), Image.Height(), Image.Data(), NULL, ColorMask, Tint);
}

void cText2SkinScreen::DrawRectangle(int x1, int y1, int x2, int y2, tColor Color)
{
	if (mCanvas) {
		mCanvas->DrawRectangle(cRect(x1 - mOrigin.X(), y1 - mOrigin.Y(), x2 - x1 + 1, y2 - y1 + 1), Color);
		return;
	}
	Touch(x1, y1, x2, y2);
	for (int i = 0; i < mNumRegions; ++i)
		mRegions[i]->DrawRectangle(x1, y1, x2, y2, Color);
}

void cText2SkinScreen::DrawText(int x, int y, const char *s, tColor ColorFg, tColor ColorBg,
                                const cFont *Font, int Width, int Height, int Alignment)
{
	if (mCanvas) {
		// the canvas is layer 0, text with a transparent background is blended
		mCanvas->DrawText(cPoint(x - mOrigin.X(), y - mOrigin.Y()), s, ColorFg, ColorBg, Font, Width, Height, Alignment);
		return;
	}
	Touch(x, y, x + (Width ? Width : Font->Width(s)) - 1, y + (Height ? Height : Font->Height()) - 1);
	for (int i = 0; i < mNumRegions; ++i)
		mRegions[i]->DrawText(x, y, s, ColorFg, ColorBg, Font, Width, Height, Alignment);
}

void cText2SkinScreen::DrawEllipse(int x1, int y1, int x2, int y2, tColor Color, int Quadrants)
{
	if (mCanvas) {
		mCanvas->DrawEllipse(cRect(x1 - mOrigin.X(), y1 - mOrigin.Y(), x2 - x1 + 1, y2 - y1 + 1), Color, Quadrants);
		return;
	}
	Touch(x1, y1, x2, y2);
	for (int i = 0; i < mNumRegions; ++i)
		mRegions[i]->DrawEllipse(x1, y1, x2, y2, Color, Quadrants);
}

void cText2SkinScreen::DrawSlope(int x1, int y1, int x2, int y2, tColor Color, int Type)
{
	if (mCanvas) {
		mCanvas->DrawSlope(cRect(x1 - mOrigin.X(), y1 - mOrigin.Y(), x2 - x1 + 1, y2 - y1 + 1), Color, Type);
		return;
	}
	Touch(x1, y1, x2, y2);
	for (int i = 0; i < mNumRegions; ++i)
		mRegions[i]->DrawSlope(x1, y1, x2, y2, Color, Type);
}

void cText2SkinScreen::Flush(void)
{
	if (mCanvas) {
		// hand only the changed rectangle to the OSD
		{
			LOCK_PIXMAPS;
			cRect r = mCanvas->DirtyDrawPort();
			int stride = mCanvas->DrawPort().Width();
			const tColor *pixels = mCanvas->Pixels();
			if (!mShownValid) {
				// new OSD or cleared canvas: hand over everything once
				r = cRect(cPoint(0, 0), mCanvas->DrawPort().Size());
				mShown.assign(pixels, pixels + stride * mCanvas->DrawPort().Height());
				mShownValid = true;
			}
			else if (!r.IsEmpty()) {
				// shrink the dirty rectangle to the pixels that differ from the OSD
				int top = -1, bottom = -1, left = r.Right() + 1, right = r.Left() - 1;
				for (int iy = r.Top(); iy <= r.Bottom(); ++iy) {
					const tColor *a = pixels + iy * stride;
					const tColor *b = &mShown[iy * stride];
					if (memcmp(a + r.Left(), b + r.Left(), r.Width() * sizeof(tColor)) == 0)
						continue;
					if (top < 0)
						top = iy;
					bottom = iy;
					int x1 = r.Left();
					while (a[x1] == b[x1])
						++x1;
					int x2 = r.Right();
					while (a[x2] == b[x2])
						--x2;
					left = std::min(left, x1);
					right = std::max(right, x2);
				}
				r = top < 0 ? cRect() : cRect(left, top, right - left + 1, bottom - top + 1);
				// remember what the OSD gets
				for (int iy = r.Top(); iy <= r.Bottom() && !r.IsEmpty(); ++iy)
					memcpy(&mShown[iy * stride + r.Left()], pixels + iy * stride + r.Left(),
					       r.Width() * sizeof(tColor));
			}
			if (!r.IsEmpty()) {
				cImage part(r.Size());
				const tColor *src = pixels + r.Top() * stride + r.Left();
				tColor *dst = (tColor *)part.Data();
				for (int iy = 0; iy < r.Height(); ++iy, src += stride, dst += r.Width())
					memcpy(dst, src, r.Width() * sizeof(tColor));
				mOsd->DrawImage(r.Point(), part);
			}
			mCanvas->SetClean();
		}
		mOsd->Flush();
		return;
	}

	for (int i = 0; i < mNumRegions; ++i) {
		// windows without drawing since the last flush need no copy
		if (!mTouched[i])
			continue;
		if (mOffScreen)
			mScreen->DrawBitmap(mRegions[i]->X0(), mRegions[i]->Y0(), *mRegions[i]);
		else
			mOsd->DrawBitmap(mRegions[i]->X0(), mRegions[i]->Y0(), *mRegions[i]);
		mTouched[i] = false;
	}
	if (!mOffScreen)
		mOsd->Flush();
}

void cText2SkinScreen::DrawBitmapOverlay(cBitmap &Dest, int x, int y, cBitmap &Bitmap,
                                         const tColor *ColorMask)
{
	const tIndex *bitmap = Dest.Data(0, 0);
	if (bitmap && Bitmap.Data(0, 0) && Dest.Intersects(x, y, x + Bitmap.Width() - 1, y + Bitmap.Height() - 1)) {
		if (Dest.Covers(x, y, x + Bitmap.Width() - 1, y + Bitmap.Height() - 1))
			Dest.Reset();
		x -= Dest.X0();
		y -= Dest.Y0();
		tIndex Indexes[MAXNUMCOLORS];
		Dest.Take(Bitmap, &Indexes);
		tIndex Mask, *indexMask = NULL;
		if (ColorMask != NULL) {
			Mask = Dest.Index(*ColorMask);
			indexMask = &Mask;
		}
		for (int ix = 0; ix < Bitmap.Width(); ix++) {
			for (int iy = 0; iy < Bitmap.Height(); iy++) {
				if (indexMask == NULL || *indexMask != Indexes[int(*Bitmap.Data(ix, iy))])
					Dest.SetIndex(x + ix, y + iy, Indexes[int(*Bitmap.Data(ix, iy))]);
			}
		}
	}
}
